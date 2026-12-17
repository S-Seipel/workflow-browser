#if os(macOS)
import AppKit
import Combine
import Foundation
import UniformTypeIdentifiers
import WebKit
import WorkflowsCore

@MainActor
final class BrowserStore: ObservableObject {
    @Published private(set) var state = BrowserState.starter()
    @Published private(set) var runtime: [UUID: TabRuntimeInfo] = [:]
    @Published var addressDraft = ""
    @Published var addressFocusRequest = 0
    @Published var addressIsEditing = false
    @Published var banner: String?
    @Published var isPersistenceBlocked = false
    @Published var showSettings = false

    let downloads = DownloadCoordinator()
    private let snapshotStore: SnapshotStore
    private let blocker = ContentBlocking()
    private var sessions: [UUID: WebSession] = [:]
    private var dataStores: [UUID: WKWebsiteDataStore] = [:]
    private var activeTabID: UUID?
    private let persistenceWork = CoalescedWork(delay: 0.4)
    private let resourceTrimWork = CoalescedWork(delay: 0.8)
    private var pressureSource: DispatchSourceMemoryPressure?
    private var memoryPressure: MemoryPressure = .normal
    private var lastSaveFailed = false
    private var instanceLock: WorkspaceInstanceLock?
    private var terminationApproved = false

    var profile: BrowserProfile? { state.selectedProfile }
    var workflow: Workflow? { state.selectedWorkflow }
    var tab: BrowserTab? { state.selectedTab }

    var currentHost: String? {
        let raw = tab.flatMap { runtime[$0.id]?.url ?? $0.url }
        return raw.flatMap(URL.init(string:))?.host?.lowercased()
    }

    var diagnosticsText: String {
        let paused = runtime.values.filter { $0.phase == .paused }.count
        let background = runtime.values.filter { $0.phase == .background }.count
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "desarrollo"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "local"
        return """
        Workflow Browser \(version) (\(build))
        \(ProcessInfo.processInfo.operatingSystemVersionString)
        Perfiles: \(state.profiles.count)
        Pestañas guardadas en la organización: \(state.allTabs.count)
        Vistas cargadas: \(sessions.count)
        Pausa solicitada: \(paused)
        Actividad en segundo plano: \(background)
        Presupuesto de recientes: \(state.settings.retainedTabCount)
        Google en modo oscuro: \(state.settings.googleSearchDarkEnabled ? "activado" : "desactivado")
        Presión de memoria: \(String(describing: memoryPressure))
        Descargas en curso: \(downloads.activeCount)
        Bloqueo: \(blocker.status)
        Persistencia: \(isPersistenceBlocked ? "requiere recuperación" : (lastSaveFailed ? "error de escritura" : "disponible"))
        Contraseñas de Apple: acceso al gestor; autocompletado no implementado.
        Accesos a servicios: requieren prueba en esta Mac.
        Las cantidades de vistas no son una medición de RAM.
        """
    }

    init() {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
            .appendingPathComponent("WorkflowsBrowser", isDirectory: true)
        snapshotStore = SnapshotStore(directory: directory)
        do {
            instanceLock = try WorkspaceInstanceLock(directory: directory)
            if let loaded = try snapshotStore.load() { state = loaded }
            else { try snapshotStore.save(state) }
        } catch {
            // Never autosave a fresh workspace over an unreadable or future file.
            isPersistenceBlocked = true
            if instanceLock == nil {
                banner = "No se pudo tomar acceso exclusivo a los datos. Cerrá otras instancias de Workflow Browser y comprobá los permisos de la carpeta."
            } else {
                banner = "No se pudo leer la organización guardada. Los archivos originales se conservaron. Podés recuperar la copia desde Ajustes."
            }
        }
        downloads.onMessage = { [weak self] message in self?.banner = message }
        blocker.prepare { [weak self] error in
            guard let self else { return }
            if let error { self.banner = error }
            for session in self.sessions.values { self.applyBlocking(to: session, url: session.webView.url) }
        }
        startPressureMonitoring()
        if !isPersistenceBlocked { activateSelectedTab() }
        rebuildRuntime()
    }

    func send(_ action: BrowserAction) {
        guard !isPersistenceBlocked else {
            banner = "Primero recuperá la organización guardada desde Ajustes."
            return
        }
        guard confirmDestructiveAction(action) else { return }
        state.apply(action)
        persistNow()
        reconcileSessions()
        activateSelectedTab()
    }

    func createTab(url: String? = nil) {
        guard let workflow else { return }
        send(.createTab(workflowID: workflow.id, url: url))
        if url == nil { focusAddress() }
    }

    func openStartPage() {
        guard !isPersistenceBlocked, let workflow else { return }
        addressIsEditing = false
        // A live OAuth popup can have no persistable URL. Only a tab without
        // a WebKit session is a reusable native start page.
        if let tab, tab.url == nil, sessions[tab.id] == nil {
            focusAddress()
            return
        }
        if let startTab = workflow.tabs.first(where: { $0.url == nil && sessions[$0.id] == nil }) {
            send(.selectTab(workflowID: workflow.id, tabID: startTab.id))
            focusAddress()
        } else {
            createTab()
        }
    }

    func closeCurrentTab() {
        guard let tab else { return }
        send(.closeTab(tab.id))
    }

    func reopenClosedTab() { send(.reopenLastClosedTab) }
    func focusAddress() { addressFocusRequest += 1 }

    func navigateAddress() {
        guard !isPersistenceBlocked else { return }
        guard let url = URLPolicy.navigableURL(from: addressDraft) else {
            banner = "Escribí una dirección web o una búsqueda."
            return
        }
        if let tab, let current = sessions[tab.id], current.hasEditedForm,
           !confirm("Cambiar de página", detail: "Esta página tiene entradas de formulario. Los cambios que el sitio no haya guardado pueden perderse.", action: "Continuar") {
            return
        }
        if tab == nil, let workflow {
            state.apply(.createTab(workflowID: workflow.id, url: nil))
        }
        guard let tab else { return }
        state.apply(.updateTabMetadata(tabID: tab.id, title: nil, url: URLPolicy.persistentURL(url)))
        persistNow()
        guard let session = sessions[tab.id] ?? makeSession(tab.id) else { return }
        activeTabID = tab.id
        session.lastUsedAt = Date()
        session.load(url)
        addressIsEditing = false
        rebuildRuntime()
        scheduleResourceTrim()
    }

    func goBack() {
        guard let tab, let session = sessions[tab.id], session.webView.canGoBack,
              confirmNavigationAway(session) else { return }
        session.webView.goBack()
    }

    func goForward() {
        guard let tab, let session = sessions[tab.id], session.webView.canGoForward,
              confirmNavigationAway(session) else { return }
        session.webView.goForward()
    }

    func reload() {
        guard let tab else { return }
        if let session = sessions[tab.id] {
            guard confirmNavigationAway(session) else { return }
            if session.webView.url != nil { session.webView.reload() }
            else if let raw = tab.url, let url = URL(string: raw) { session.load(url) }
        } else {
            activateSelectedTab()
        }
    }

    func stop() {
        guard let tab else { return }
        sessions[tab.id]?.webView.stopLoading()
    }

    func webViewForSelectedTab() -> WKWebView? {
        guard let tab else { return nil }
        return sessions[tab.id]?.webView
    }

    private func activateSelectedTab() {
        let previous = activeTabID
        activeTabID = tab?.id
        if previous != activeTabID {
            // Actual removal occurs both here and in the native host.
            if let previous { sessions[previous]?.webView.removeFromSuperview() }
            addressIsEditing = false
        }
        guard let tab else {
            addressDraft = ""
            rebuildRuntime()
            scheduleResourceTrim()
            return
        }
        if sessions[tab.id] == nil, let raw = tab.url, let url = URL(string: raw) {
            makeSession(tab.id)?.load(url)
        }
        if let session = sessions[tab.id] {
            session.lastUsedAt = Date()
            addressDraft = session.webView.url?.absoluteString ?? tab.url ?? ""
        } else {
            addressDraft = tab.url ?? ""
        }
        updateSessionPolicies()
        rebuildRuntime()
        scheduleResourceTrim()
    }

    private func makeSession(_ id: UUID, configuration supplied: WKWebViewConfiguration? = nil) -> WebSession? {
        guard let location = state.location(of: id),
              let profile = state.profiles.first(where: { $0.id == location.profileID }) else { return nil }
        let configuration = supplied ?? WKWebViewConfiguration()
        if let existing = dataStores[profile.dataStoreID] {
            configuration.websiteDataStore = existing
        } else {
            let dataStore = WKWebsiteDataStore(forIdentifier: profile.dataStoreID)
            dataStores[profile.dataStoreID] = dataStore
            configuration.websiteDataStore = dataStore
        }
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.inactiveSchedulingPolicy = .suspend
        // Popup configurations may share the parent's content controller.
        // A dedicated controller avoids duplicate handler registration and
        // prevents destroying a popup from removing the parent's handler.
        configuration.userContentController = WKUserContentController()
        let session = WebSession(id: id, profileID: profile.id, configuration: configuration, owner: self)
        sessions[id] = session
        session.configure(
            keepAlive: location.tab.keepAlive,
            inspectable: state.settings.inspectorEnabled,
            googleSearchDarkEnabled: state.settings.googleSearchDarkEnabled
        )
        applyBlocking(to: session, url: location.tab.url.flatMap(URL.init(string:)))
        return session
    }

    func makePopup(from parent: WebSession, configuration: WKWebViewConfiguration) -> WKWebView? {
        guard !isPersistenceBlocked, let parentLocation = state.location(of: parent.id) else { return nil }
        // Use WebKit's supplied configuration to preserve the related-view/opener
        // relationship, and the parent's data store to preserve profile isolation.
        state.apply(.createTab(workflowID: parentLocation.workflowID, url: nil))
        guard let newTab = state.selectedTab,
              let child = makeSession(newTab.id, configuration: configuration) else { return nil }
        child.parentTabID = parent.id
        parent.childTabIDs.insert(child.id)
        persistNow()
        activateSelectedTab()
        return child.webView
    }

    func closePopup(_ id: UUID) {
        let parentID = sessions[id]?.parentTabID
        send(.closeTab(id))
        if state.location(of: id) == nil,
           let parentID, let location = state.location(of: parentID) {
            send(.selectTab(workflowID: location.workflowID, tabID: parentID))
        }
    }

    func sessionHasNoOpener(_ session: WebSession) {
        guard sessions[session.id] === session, let parentID = session.parentTabID else { return }
        session.parentTabID = nil
        let parent = sessions[parentID]
        parent?.childTabIDs.remove(session.id)
        updateSessionPolicies()
        session.refresh()
        parent?.refresh()
        scheduleResourceTrim()
    }

    func sessionDidUpdate(_ session: WebSession) {
        guard sessions[session.id] === session, let location = state.location(of: session.id) else { return }
        let safeURL = session.webView.url.flatMap(URLPolicy.persistentURL)
        let title = session.info.title.isEmpty ? nil : session.info.title
        if (safeURL != nil && safeURL != location.tab.url) || (title != nil && title != location.tab.title) {
            state.apply(.updateTabMetadata(tabID: session.id, title: title, url: safeURL))
            schedulePersistence()
        }
        if session.id == tab?.id, !addressIsEditing {
            addressDraft = session.info.url ?? location.tab.url ?? ""
        }
        var updated = session.info
        updated.phase = phase(for: session)
        runtime[session.id] = updated
        if !updated.isBusy { scheduleResourceTrim() }
    }

    private func phase(for session: WebSession) -> TabPhase {
        if session.id == activeTabID { return .active }
        if state.location(of: session.id)?.tab.keepAlive == true
            || session.hasPlayingMedia || session.isCapturing || session.hasOpenerRelationship {
            return .background
        }
        return .paused
    }

    private func rebuildRuntime() {
        var result: [UUID: TabRuntimeInfo] = [:]
        for location in state.allTabs {
            if let session = sessions[location.tab.id] {
                var info = session.info
                info.phase = phase(for: session)
                info.isBusy = session.hasRetentionActivity
                result[location.tab.id] = info
            } else {
                result[location.tab.id] = TabRuntimeInfo(
                    id: location.tab.id, phase: .saved, title: location.tab.title, url: location.tab.url
                )
            }
        }
        runtime = result
    }

    private func reconcileSessions() {
        // Crossing a profile boundary recreates the view; cookie stores are
        // never switched on an already loaded page.
        let obsolete = sessions.values.filter { session in
            state.location(of: session.id)?.profileID != session.profileID
        }.map(\.id)
        obsolete.forEach(discard)
        let liveDataStoreIDs = Set(state.profiles.map(\.dataStoreID))
        dataStores = dataStores.filter { liveDataStoreIDs.contains($0.key) }
        updateSessionPolicies()
        for session in sessions.values { applyBlocking(to: session, url: session.webView.url) }
    }

    private func updateSessionPolicies() {
        for session in sessions.values {
            guard let tab = state.location(of: session.id)?.tab else { continue }
            session.configure(
                keepAlive: tab.keepAlive || session.hasOpenerRelationship,
                inspectable: state.settings.inspectorEnabled,
                googleSearchDarkEnabled: state.settings.googleSearchDarkEnabled
            )
        }
    }

    func scheduleResourceTrim() {
        // Allows navigation/activity events and the view detachment to settle.
        // Further events keep this deadline instead of postponing it forever.
        resourceTrimWork.schedule { [weak self] in self?.trimResources() }
    }

    private func trimResources() {
        resourceTrimWork.cancel()
        let candidates = sessions.values.compactMap { session -> RetentionCandidate? in
            guard let tab = state.location(of: session.id)?.tab else { return nil }
            return RetentionCandidate(
                id: session.id,
                lastUsedAt: session.lastUsedAt,
                isProtected: tab.isProtected,
                keepAlive: tab.keepAlive,
                isBusy: session.hasRetentionActivity
            )
        }
        let evictions = RetentionPolicy.evictions(
            candidates: candidates, activeTabID: activeTabID,
            retainedLimit: state.settings.retainedTabCount, pressure: memoryPressure
        )
        evictions.forEach(discard)
        rebuildRuntime()
    }

    func releaseTab(_ id: UUID) {
        guard id != activeTabID else {
            banner = "Para liberar esta pestaña, cambiá primero a otra."
            return
        }
        guard let session = sessions[id] else { return }
        let protected = state.location(of: id)?.tab.isProtected == true
            || state.location(of: id)?.tab.keepAlive == true
        if session.hasRetentionActivity || protected {
            guard confirm("Liberar esta página", detail: "Hay actividad o protección en esta pestaña. Se recargará al volver y podría perder contenido sin guardar.", action: "Liberar") else { return }
        }
        discard(id)
        rebuildRuntime()
    }

    func pauseCurrentWorkflow() {
        guard let workflow else { return }
        let ids = workflow.tabs.map(\.id).filter { $0 != activeTabID && sessions[$0] != nil }
        guard !ids.isEmpty else { banner = "No hay otras páginas cargadas en este workflow."; return }
        let risky = ids.contains { id in
            sessions[id]?.hasRetentionActivity == true
                || state.location(of: id)?.tab.isProtected == true
                || state.location(of: id)?.tab.keepAlive == true
        }
        if risky, !confirm("Liberar páginas inactivas", detail: "Algunas tienen actividad o protección. Su contenido se recargará al volver.", action: "Liberar") { return }
        ids.forEach(discard)
        rebuildRuntime()
    }

    private func discard(_ id: UUID) {
        guard let session = sessions.removeValue(forKey: id) else { return }
        if let parentID = session.parentTabID { sessions[parentID]?.childTabIDs.remove(id) }
        for childID in session.childTabIDs { sessions[childID]?.parentTabID = nil }
        session.destroy()
        updateSessionPolicies()
    }

    func applyBlocking(to session: WebSession, url: URL?) {
        blocker.apply(to: session.webView, topLevelURL: url, settings: state.settings)
    }

    func toggleBlockingForCurrentSite() {
        guard let host = currentHost else { return }
        var settings = state.settings
        if settings.allowedHosts.contains(host) { settings.allowedHosts.removeAll { $0 == host } }
        else { settings.allowedHosts.append(host) }
        send(.setSettings(settings))
        banner = "La excepción de \(host) quedó guardada. Recargá para aplicarla a todos sus recursos."
    }

    private func startPressureMonitoring() {
        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical], queue: .main)
        pressureSource = source
        source.setEventHandler { [weak self] in
            guard let self, let source = self.pressureSource else { return }
            let event = source.data
            if event.contains(.critical) { self.memoryPressure = .critical }
            else if event.contains(.warning) { self.memoryPressure = .warning }
            else { self.memoryPressure = .normal }
            self.trimResources()
        }
        source.resume()
    }

    private func schedulePersistence() {
        persistenceWork.schedule { [weak self] in self?.persistNow() }
    }

    private func persistNow() {
        persistenceWork.cancel()
        guard !isPersistenceBlocked else { return }
        do {
            try snapshotStore.save(state)
            lastSaveFailed = false
        } catch {
            lastSaveFailed = true
            banner = "No se pudieron guardar los últimos cambios. Revisá el espacio y los permisos de la carpeta de datos."
        }
    }

    func flushPersistence() { persistNow() }

    func restoreBackup() {
        guard instanceLock != nil else {
            banner = "Cerrá otras instancias y volvé a abrir Workflow Browser antes de recuperar datos."
            return
        }
        guard confirm("Recuperar la copia de organización", detail: "Se recuperará la última copia válida. El archivo actual se preservará para revisión y las páginas se recargarán.", action: "Recuperar") else { return }
        do {
            let recovered = try snapshotStore.restoreBackup()
            Array(sessions.keys).forEach(discard)
            state = recovered
            isPersistenceBlocked = false
            lastSaveFailed = false
            banner = "Se recuperó la copia de la organización."
            activateSelectedTab()
        } catch {
            banner = "No hay una copia válida que se pueda recuperar. Los archivos originales siguen conservados."
        }
    }

    func revealDataFolder() {
        NSWorkspace.shared.open(snapshotStore.primaryURL.deletingLastPathComponent())
    }

    func openPasswordsApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Passwords") {
            NSWorkspace.shared.open(url)
        } else {
            banner = "Abrí Contraseñas desde Aplicaciones. El autocompletado de Contraseñas de Apple no está implementado."
        }
    }

    func openInspectorHelp() {
        let alert = NSAlert()
        alert.messageText = "Inspeccionar esta página"
        alert.informativeText = "Con «Permitir inspección» activado, abrí Safari → Desarrollo y buscá Workflow Browser y esta página. Si el menú no aparece, activá las funciones para desarrolladores en Ajustes avanzados de Safari. Esta versión usa el inspector público de Safari."
        alert.addButton(withTitle: "Entendido")
        alert.runModal()
    }

    func exportWorkspace() {
        guard !isPersistenceBlocked else { banner = "Recuperá primero una organización válida."; return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Workflow-Browser-organizacion.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SnapshotStore.encode(state).write(to: url, options: .atomic)
            banner = "Se exportó la organización. Las contraseñas y cookies no se incluyen."
        } catch {
            banner = "No se pudo exportar la organización."
        }
    }

    func importWorkspace() {
        guard !isPersistenceBlocked else { banner = "Recuperá primero los archivos actuales desde la copia."; return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 8_000_000 else { banner = "El archivo de organización es demasiado grande."; return }
            let imported = try SnapshotStore.decode(Data(contentsOf: url))
            guard confirm("Importar organización", detail: "Esto reemplaza los perfiles y workflows de la organización actual. Las páginas se recargarán. Se conserva una copia de los metadatos anteriores.", action: "Importar") else { return }
            persistenceWork.cancel()
            try snapshotStore.save(imported)
            Array(sessions.keys).forEach(discard)
            state = imported
            let liveDataStoreIDs = Set(state.profiles.map(\.dataStoreID))
            dataStores = dataStores.filter { liveDataStoreIDs.contains($0.key) }
            banner = "Organización importada."
            activateSelectedTab()
        } catch {
            banner = "El archivo no es una organización válida y compatible. No se modificaron los datos."
        }
    }

    private func confirmNavigationAway(_ session: WebSession) -> Bool {
        !session.hasEditedForm || confirm(
            "Abandonar esta página",
            detail: "Hay entradas de formulario. El sitio podría no haber guardado todos los cambios.",
            action: "Continuar"
        )
    }

    private func confirmDestructiveAction(_ action: BrowserAction) -> Bool {
        let affected: [UUID]
        switch action {
        case .closeTab(let id): affected = [id]
        case .deleteProfile(let id):
            affected = state.allTabs.filter { $0.profileID == id }.map { $0.tab.id }
        case .deleteWorkflow(let id):
            affected = state.allTabs.filter { $0.workflowID == id }.map { $0.tab.id }
        case .moveTab(let id, let workflowID):
            let source = state.location(of: id)?.profileID
            let target = state.profiles.first { $0.workflows.contains { $0.id == workflowID } }?.id
            affected = source == target ? [] : [id]
        default: affected = []
        }
        guard affected.contains(where: { sessions[$0]?.hasOngoingActivity == true }) else { return true }
        return confirm(
            "Hay páginas con actividad",
            detail: "Esta acción puede interrumpir medios, ventanas de acceso o formularios sin guardar.",
            action: "Continuar"
        )
    }

    func confirmTermination() -> Bool {
        if terminationApproved { return true }
        flushPersistence()
        let activity = sessions.values.contains { $0.hasOngoingActivity }
        guard activity || downloads.activeCount > 0 || lastSaveFailed else {
            terminationApproved = true
            return true
        }
        var detail = "Tus perfiles, workflows y pestañas se recuperarán al abrir."
        if lastSaveFailed { detail = "No se pudieron guardar los últimos cambios de organización." }
        if activity { detail += "\nLas páginas tienen actividad o formularios que podrían no estar guardados." }
        if downloads.activeCount > 0 { detail += "\nHay descargas en curso que se cancelarán." }
        guard confirm("Cerrar Workflow Browser", detail: detail, action: "Cerrar") else { return false }
        terminationApproved = true
        downloads.cancelAll()
        return true
    }

    private func confirm(_ title: String, detail: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: action)
        alert.addButton(withTitle: "Cancelar")
        return alert.runModal() == .alertFirstButtonReturn
    }
}
#endif
