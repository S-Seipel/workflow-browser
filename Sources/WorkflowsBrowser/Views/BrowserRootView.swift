#if os(macOS)
import AppKit
import Combine
import SwiftUI
import WorkflowsCore

@MainActor
struct BrowserRootView: View {
    @ObservedObject var store: BrowserStore
    @ObservedObject var updater: BrowserUpdater
    @StateObject private var uiState = BrowserRootUIState()
    @FocusState private var addressFocused: Bool

    private var runtime: TabRuntimeInfo? {
        guard let id = store.tab?.id else { return nil }
        return store.runtime[id]
    }

    var body: some View {
        VStack(spacing: 0) {
            if store.isPersistenceBlocked {
                recoveryBanner
            } else if let banner = store.banner {
                messageBanner(banner)
            }
            HStack(spacing: 0) {
                workflowSidebar
                    .frame(width: 194)
                Divider()
                center
                    .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                profileRail
                    .frame(width: 102)
            }
            footer
        }
        .frame(minWidth: 780, minHeight: 540)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(.indigo)
        .sheet(item: $uiState.nameRequest, content: nameEditor)
        .sheet(isPresented: $store.showSettings) {
            BrowserSettingsView(store: store, updater: updater)
        }
        .alert(
            uiState.deletion?.title ?? "Eliminar",
            isPresented: Binding(
                get: { uiState.deletion != nil },
                set: { if !$0 { uiState.deletion = nil } }
            ),
            presenting: uiState.deletion
        ) { request in
            Button("Cancelar", role: .cancel) { uiState.deletion = nil }
            Button("Eliminar", role: .destructive) {
                switch request {
                case .profile(let id, _): store.send(.deleteProfile(id))
                case .workflow(let id, _): store.send(.deleteWorkflow(id))
                }
                uiState.deletion = nil
            }
        } message: { request in
            Text(request.message)
        }
        .onChange(of: store.addressFocusRequest) { _, _ in
            focusAddressField()
        }
        .onChange(of: addressFocused) { _, isEditing in
            store.addressIsEditing = isEditing
        }
        .onChange(of: store.tab?.id) { _, _ in
            if store.tab?.url == nil && store.webViewForSelectedTab() == nil {
                focusAddressField()
            } else {
                addressFocused = false
                store.addressIsEditing = false
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .workflowsCreateProfile)) { _ in
            uiState.nameRequest = .createProfile
        }
        .onReceive(NotificationCenter.default.publisher(for: .workflowsCreateWorkflow)) { _ in
            if let profileID = store.profile?.id { uiState.nameRequest = .createWorkflow(profileID) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .workflowsCloseContext)) { _ in
            if store.showSettings {
                store.showSettings = false
            } else if uiState.nameRequest != nil {
                uiState.nameRequest = nil
            } else if uiState.deletion != nil {
                uiState.deletion = nil
            } else {
                store.addressIsEditing = false
                store.closeCurrentTab()
            }
        }
    }

    private var workflowSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Workflows")
                        .font(.system(size: 16, weight: .semibold))
                    Text(store.profile?.name ?? "Elegí un perfil")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                BrowserIconButton(symbol: "plus", label: "Nuevo workflow", isDisabled: store.profile == nil) {
                    if let id = store.profile?.id { uiState.nameRequest = .createWorkflow(id) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 19)
            ScrollView {
                VStack(spacing: 5) {
                    if let profile = store.profile {
                        ForEach(profile.workflows.filter { !$0.isArchived }) { workflow in
                            BrowserWorkflowRow(
                                name: workflow.name,
                                detail: workflowDetail(id: workflow.id, tabs: workflow.tabs.map(\.id)),
                                isSelected: workflow.id == store.workflow?.id
                            ) {
                                store.addressIsEditing = false
                                store.send(.selectWorkflow(profileID: profile.id, workflowID: workflow.id))
                                addressFocused = false
                            }
                            .contextMenu {
                                Button("Renombrar…", systemImage: "pencil") {
                                    uiState.nameRequest = .renameWorkflow(workflow.id, workflow.name)
                                }
                                Button("Duplicar", systemImage: "doc.on.doc") {
                                    store.send(.duplicateWorkflow(workflow.id))
                                }
                                Divider()
                                Button("Archivar", systemImage: "archivebox") {
                                    store.send(.archiveWorkflow(workflow.id, true))
                                }
                                .disabled(profile.workflows.filter { !$0.isArchived }.count <= 1)
                                Button("Eliminar…", systemImage: "trash", role: .destructive) {
                                    uiState.deletion = .workflow(workflow.id, workflow.name)
                                }
                                .disabled(profile.workflows.count <= 1)
                            }
                        }
                        let archived = profile.workflows.filter(\.isArchived)
                        if !archived.isEmpty {
                            DisclosureGroup(isExpanded: $uiState.archiveExpanded) {
                                VStack(spacing: 4) {
                                    ForEach(archived) { workflow in
                                        BrowserWorkflowRow(
                                            name: workflow.name,
                                            detail: "Recuperar workflow",
                                            isSelected: false,
                                            isArchived: true
                                        ) {
                                            store.addressIsEditing = false
                                            store.send(.archiveWorkflow(workflow.id, false))
                                            store.send(.selectWorkflow(profileID: profile.id, workflowID: workflow.id))
                                        }
                                        .contextMenu {
                                            Button("Recuperar") {
                                                store.send(.archiveWorkflow(workflow.id, false))
                                            }
                                            Button("Eliminar…", role: .destructive) {
                                                uiState.deletion = .workflow(workflow.id, workflow.name)
                                            }
                                        }
                                    }
                                }
                                .padding(.top, 5)
                            } label: {
                                Label("Archivo", systemImage: "archivebox")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.top, 17)
                        }
                    }
                }
                .padding(.horizontal, 9)
                .padding(.bottom, 15)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 8) {
                Label("Equilibrado", systemImage: "leaf")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.teal)
                Text("La pausa conserva memoria. Las páginas guardadas se recargan al volver.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
        }
        .background(.regularMaterial)
    }

    private var profileRail: some View {
        VStack(spacing: 10) {
            Text("PERFILES")
                .font(.system(size: 10, weight: .medium))
                .tracking(1)
                .foregroundStyle(.secondary)
                .padding(.top, 22)
                .padding(.bottom, 3)
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(store.state.profiles) { profile in
                        BrowserProfileButton(
                            name: profile.name,
                            detail: profileDetail(id: profile.id, tabs: profile.workflows.flatMap { $0.tabs.map(\.id) }),
                            isSelected: profile.id == store.profile?.id
                        ) {
                            store.addressIsEditing = false
                            store.send(.selectProfile(profile.id))
                            addressFocused = false
                        }
                        .contextMenu {
                            Button("Renombrar…", systemImage: "pencil") {
                                uiState.nameRequest = .renameProfile(profile.id, profile.name)
                            }
                            Button("Eliminar perfil…", systemImage: "trash", role: .destructive) {
                                uiState.deletion = .profile(profile.id, profile.name)
                            }
                            .disabled(store.state.profiles.count <= 1)
                        }
                    }
                }
                .padding(.horizontal, 8)
            }
            Spacer(minLength: 0)
            BrowserIconButton(symbol: "person.badge.plus", label: "Nuevo perfil") {
                uiState.nameRequest = .createProfile
            }
            BrowserIconButton(symbol: "gearshape", label: "Ajustes") {
                store.showSettings = true
            }
            .padding(.bottom, 15)
        }
        .background(.regularMaterial)
    }

    private var center: some View {
        VStack(spacing: 0) {
            tabsBar
            navigationBar
            if runtime?.isLoading == true {
                ProgressView(value: min(max(runtime?.progress ?? 0, 0), 1))
                    .progressViewStyle(.linear)
                    .tint(.teal)
                    .frame(height: 2)
            } else {
                Color.clear.frame(height: 2)
            }
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var tabsBar: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    if let workflow = store.workflow {
                        ForEach(workflow.tabs) { tab in
                            BrowserTabButton(
                                title: store.runtime[tab.id]?.title.nonempty ?? tab.title.nonempty ?? "Nueva pestaña",
                                detail: tabDetail(tab.id),
                                isSelected: tab.id == store.tab?.id,
                                isLoading: store.runtime[tab.id]?.isLoading == true,
                                isPinned: tab.isPinned,
                                isProtected: tab.isProtected,
                                keepAlive: tab.keepAlive,
                                select: {
                                    store.addressIsEditing = false
                                    store.send(.selectTab(workflowID: workflow.id, tabID: tab.id))
                                    addressFocused = false
                                },
                                close: { store.send(.closeTab(tab.id)) }
                            )
                            .contextMenu {
                                Button(tab.isPinned ? "Desfijar pestaña" : "Fijar pestaña", systemImage: "pin") {
                                    store.send(.setTabPinned(tab.id, !tab.isPinned))
                                }
                                Button(tab.isProtected ? "Quitar protección de memoria" : "Proteger contra recarga", systemImage: "hand.raised") {
                                    store.send(.setTabProtected(tab.id, !tab.isProtected))
                                }
                                Button(tab.keepAlive ? "Permitir pausa" : "Mantener activa", systemImage: "bolt") {
                                    store.send(.setTabKeepAlive(tab.id, !tab.keepAlive))
                                }
                                Divider()
                                Button("Duplicar pestaña", systemImage: "doc.on.doc") {
                                    store.send(.createTab(workflowID: workflow.id, url: tab.url))
                                }
                                if let profile = store.profile {
                                    let destinations = profile.workflows.filter { !$0.isArchived && $0.id != workflow.id }
                                    if !destinations.isEmpty {
                                        Menu("Mover a workflow") {
                                            ForEach(destinations) { destination in
                                                Button(destination.name) {
                                                    store.send(.moveTab(tabID: tab.id, toWorkflowID: destination.id))
                                                }
                                            }
                                        }
                                    }
                                }
                                Button("Guardar y liberar memoria", systemImage: "tray.and.arrow.down") {
                                    store.releaseTab(tab.id)
                                }
                                .disabled(tab.id == store.tab?.id || tab.isProtected || tab.keepAlive)
                                Divider()
                                Button("Cerrar pestaña", systemImage: "xmark") {
                                    store.send(.closeTab(tab.id))
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
            }
            BrowserIconButton(symbol: "plus", label: "Nueva pestaña · ⌘T") {
                store.addressIsEditing = false
                store.createTab()
                store.focusAddress()
            }
            .padding(.trailing, 8)
        }
        .frame(height: 49)
        .background(.ultraThinMaterial)
    }

    private var navigationBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 1) {
                BrowserIconButton(symbol: "chevron.left", label: "Atrás", isDisabled: runtime?.canGoBack != true) {
                    store.goBack()
                }
                BrowserIconButton(symbol: "chevron.right", label: "Adelante", isDisabled: runtime?.canGoForward != true) {
                    store.goForward()
                }
                BrowserIconButton(
                    symbol: runtime?.isLoading == true ? "xmark" : "arrow.clockwise",
                    label: runtime?.isLoading == true ? "Detener carga" : "Recargar · ⌘R",
                    isDisabled: store.tab?.url == nil && runtime?.url == nil && runtime?.isLoading != true
                ) {
                    if runtime?.isLoading == true { store.stop() } else { store.reload() }
                }
            }
            HStack(spacing: 8) {
                Image(systemName: addressSymbol)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                TextField("Buscar o escribir una dirección", text: $store.addressDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($addressFocused)
                    .onSubmit {
                        addressFocused = false
                        store.addressIsEditing = false
                        store.navigateAddress()
                    }
                    .onExitCommand {
                        store.addressDraft = runtime?.url ?? store.tab?.url ?? ""
                        addressFocused = false
                        store.addressIsEditing = false
                    }
                    .accessibilityLabel("Dirección o búsqueda")
                if store.tab?.keepAlive == true {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.teal)
                        .help("Esta pestaña se mantiene activa.")
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(addressFocused ? Color.indigo.opacity(0.55) : Color.primary.opacity(0.07), lineWidth: 1)
            }
            Menu {
                Button(blockingSiteLabel) { store.toggleBlockingForCurrentSite() }
                    .disabled(store.currentHost == nil)
                if let tab = store.tab {
                    Button(tab.keepAlive ? "Permitir pausa de esta pestaña" : "Mantener esta pestaña activa") {
                        store.send(.setTabKeepAlive(tab.id, !tab.keepAlive))
                    }
                    Button(tab.isProtected ? "Quitar protección de memoria" : "Proteger esta pestaña contra recarga") {
                        store.send(.setTabProtected(tab.id, !tab.isProtected))
                    }
                }
                Divider()
                Button("Cómo abrir el inspector web…") { store.openInspectorHelp() }
                Button("Ajustes…") { store.showSettings = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 25, height: 28)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Opciones de página")
            .accessibilityLabel("Opciones de página")
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(.bar)
    }

    @ViewBuilder
    private var page: some View {
        // A live popup can intentionally have no persistable URL during login.
        // Its native view must remain visible, even for about:blank/callbacks.
        if let webView = store.webViewForSelectedTab() {
            ZStack {
                WebViewHost(webView: webView)
                if let error = runtime?.error {
                    BrowserNavigationErrorView(message: error, retry: { store.reload() }, editAddress: { store.focusAddress() })
                }
            }
        } else if store.isPersistenceBlocked {
            VStack(spacing: 15) {
                Image(systemName: "externaldrive.badge.exclamationmark")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.orange)
                Text("Revisemos la organización guardada.")
                    .font(.title3)
                Button("Abrir diagnóstico") { store.showSettings = true }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let tab = store.tab, tab.url == nil {
            BrowserNewTabView(
                profile: store.profile?.name ?? "Perfil",
                workflow: store.workflow?.name ?? "Workflow",
                navigate: { address in
                    addressFocused = false
                    store.addressIsEditing = false
                    store.addressDraft = address
                    store.navigateAddress()
                },
                focusAddress: { store.focusAddress() }
            )
        } else if store.tab != nil {
            ProgressView("Preparando página…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 17) {
                Image(systemName: "rectangle.stack.badge.plus")
                    .font(.system(size: 31, weight: .light))
                    .foregroundStyle(.indigo)
                Text("Tu próximo espacio empieza acá.")
                    .font(.title3)
                Button("Nueva pestaña") {
                    store.createTab()
                    store.focusAddress()
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Text(store.profile?.name ?? "Workflow Browser")
            Image(systemName: "chevron.right").font(.system(size: 7))
            Text(store.workflow?.name ?? "Sin workflow")
            Spacer()
            if let tab = store.tab {
                if tab.keepAlive {
                    Label("Mantener activa", systemImage: "bolt.fill")
                        .foregroundStyle(.teal)
                } else if tab.isProtected {
                    Label("Protegida contra recarga", systemImage: "hand.raised")
                } else {
                    Text(tabDetail(tab.id))
                }
            }
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.bar)
    }

    private var recoveryBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 5) {
                Text("El guardado necesita atención")
                    .font(.callout.weight(.medium))
                Text(store.banner ?? "No se reemplazó el archivo de organización. Revisá el diagnóstico antes de continuar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 10)
            Button("Revisar") { store.showSettings = true }
            Button("Mostrar archivos") { store.revealDataFolder() }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.09))
    }

    private func messageBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(.indigo)
            Text(message)
                .font(.callout)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            BrowserIconButton(symbol: "xmark", label: "Cerrar aviso") { store.banner = nil }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(Color.indigo.opacity(0.07))
    }

    private var addressSymbol: String {
        guard let value = runtime?.url ?? store.tab?.url, let url = URL(string: value) else { return "magnifyingglass" }
        return url.scheme?.lowercased() == "https" ? "lock" : "globe"
    }

    private var blockingSiteLabel: String {
        guard let host = store.currentHost else { return "Bloqueo de contenido" }
        return store.state.settings.allowedHosts.contains(host)
            ? "Activar bloqueo en \(host)"
            : "Permitir contenido en \(host)"
    }

    private func tabDetail(_ id: UUID) -> String {
        guard let phase = store.runtime[id]?.phase else { return "Guardada" }
        switch phase {
        case .active: return "Activa"
        case .paused: return "En pausa"
        case .saved: return "Guardada"
        case .background: return "En segundo plano"
        }
    }

    private func workflowDetail(id: UUID, tabs: [UUID]) -> String {
        if id == store.workflow?.id { return "Actual" }
        return inactiveDetail(tabs)
    }

    private func profileDetail(id: UUID, tabs: [UUID]) -> String {
        if id == store.profile?.id { return "En uso" }
        return inactiveDetail(tabs)
    }

    private func inactiveDetail(_ ids: [UUID]) -> String {
        let entries = ids.compactMap { store.runtime[$0] }
        if entries.contains(where: { $0.isBusy || $0.phase == .background || $0.phase == .active }) { return "Con actividad" }
        if entries.contains(where: { $0.phase == .paused }) { return "En pausa" }
        return "Guardado"
    }

    private func focusAddressField() {
        store.addressIsEditing = true
        addressFocused = true
        DispatchQueue.main.async {
            NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
        }
    }

    @ViewBuilder
    private func nameEditor(_ request: BrowserNameRequest) -> some View {
        BrowserNameEditor(title: request.title, prompt: request.prompt, initialValue: request.initialValue, submitLabel: request.submitLabel) { value in
            switch request {
            case .createProfile:
                store.send(.createProfile(name: value))
            case .renameProfile(let id, _):
                store.send(.renameProfile(id, value))
            case .createWorkflow(let profileID):
                store.send(.createWorkflow(profileID: profileID, name: value))
            case .renameWorkflow(let id, _):
                store.send(.renameWorkflow(id, value))
            }
            uiState.nameRequest = nil
        }
        .id(request.id)
    }
}

@MainActor
private final class BrowserRootUIState: ObservableObject {
    @Published var nameRequest: BrowserNameRequest?
    @Published var deletion: BrowserDeletionRequest?
    @Published var archiveExpanded = false
}

private extension String {
    var nonempty: String? { isEmpty ? nil : self }
}

private enum BrowserNameRequest: Identifiable {
    case createProfile
    case renameProfile(UUID, String)
    case createWorkflow(UUID)
    case renameWorkflow(UUID, String)

    var id: String {
        switch self {
        case .createProfile: return "create-profile"
        case .renameProfile(let id, _): return "rename-profile-\(id)"
        case .createWorkflow(let id): return "create-workflow-\(id)"
        case .renameWorkflow(let id, _): return "rename-workflow-\(id)"
        }
    }
    var title: String {
        switch self {
        case .createProfile: return "Nuevo perfil"
        case .renameProfile: return "Renombrar perfil"
        case .createWorkflow: return "Nuevo workflow"
        case .renameWorkflow: return "Renombrar workflow"
        }
    }
    var prompt: String {
        switch self {
        case .createProfile: return "Cada perfil mantiene sus propias cuentas y datos de los sitios."
        case .renameProfile: return "Cambiá cómo aparece este perfil en la barra derecha."
        case .createWorkflow: return "Agrupá las páginas que usás para una misma actividad."
        case .renameWorkflow: return "El nuevo nombre conserva las pestañas de este workflow."
        }
    }
    var initialValue: String {
        switch self {
        case .renameProfile(_, let value), .renameWorkflow(_, let value): return value
        default: return ""
        }
    }
    var submitLabel: String {
        switch self {
        case .createProfile, .createWorkflow: return "Crear"
        default: return "Guardar"
        }
    }
}

private enum BrowserDeletionRequest {
    case profile(UUID, String)
    case workflow(UUID, String)

    var title: String {
        switch self {
        case .profile(_, let name): return "¿Eliminar el perfil «\(name)»?"
        case .workflow(_, let name): return "¿Eliminar «\(name)»?"
        }
    }
    var message: String {
        switch self {
        case .profile: return "Se quitarán sus workflows y pestañas de la organización guardada. Los datos de los sitios seguirán conservados en esta Mac. Esta acción no tiene deshacer inmediato."
        case .workflow: return "Se eliminarán el workflow y sus pestañas guardadas. Podés archivarlo en su lugar si querés conservarlo."
        }
    }
}
#endif
