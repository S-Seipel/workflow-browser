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
    @StateObject private var workflowHover = BrowserHoverPresentation<BrowserSidebar>()
    @StateObject private var profileHover = BrowserHoverPresentation<BrowserSidebar>()
    @StateObject private var tabHover = BrowserHoverPresentation<UUID>()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var addressFocused: Bool

    private var runtime: TabRuntimeInfo? {
        guard let id = store.tab?.id else { return nil }
        return store.runtime[id]
    }

    var body: some View {
        rootWithCommands
            .onDisappear(perform: resetHoverPresentation)
    }

    // Keep opaque boundaries between modifier groups. In particular, asking
    // the compiler to infer every sheet, alert, and observer in one expression
    // can exceed its type-checking budget on the macOS command-line SDK.
    private var rootLayout: some View {
        VStack(spacing: 0) {
            persistenceBanner
            browserWorkspace
            footer
        }
        .frame(minWidth: 780, minHeight: 540)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(.indigo)
    }

    @ViewBuilder
    private var persistenceBanner: some View {
        if store.isPersistenceBlocked {
            recoveryBanner
        } else if let banner = store.banner {
            messageBanner(banner)
        }
    }

    private var rootWithSheets: some View {
        rootLayout
            .sheet(item: $uiState.nameRequest, content: nameEditor)
            .sheet(isPresented: $store.showSettings) {
                BrowserSettingsView(store: store, updater: updater)
            }
    }

    private var deletionPresented: Binding<Bool> {
        Binding<Bool>(
            get: { uiState.deletion != nil },
            set: { isPresented in
                if !isPresented { cancelDeletion() }
            }
        )
    }

    private var deletionTitle: String { uiState.deletion?.title ?? "Eliminar" }

    private var rootWithDeletionAlert: some View {
        rootWithSheets
            .alert(
                deletionTitle,
                isPresented: deletionPresented,
                presenting: uiState.deletion,
                actions: deletionActions,
                message: deletionMessage
            )
    }

    @ViewBuilder
    private func deletionActions(_ request: BrowserDeletionRequest) -> some View {
        Button("Cancelar", role: .cancel, action: cancelDeletion)
        Button("Eliminar", role: .destructive) { confirmDeletion(request) }
    }

    private func deletionMessage(_ request: BrowserDeletionRequest) -> Text {
        Text(request.message)
    }

    private var rootWithFocusObservers: some View {
        rootWithDeletionAlert
            .onChange(of: store.addressFocusRequest) { _, _ in
                focusAddressField()
            }
            .onChange(of: addressFocused) { _, isEditing in
                addressEditingChanged(isEditing)
            }
    }

    private var workflowTabIDs: [UUID] {
        store.workflow?.tabs.map(\.id) ?? []
    }

    private var rootWithSelectionObservers: some View {
        rootWithFocusObservers
            .onChange(of: store.tab?.id) { _, _ in selectedTabChanged() }
            .onChange(of: store.workflow?.id) { _, _ in tabHover.dismiss() }
            .onChange(of: workflowTabIDs) { _, ids in workflowTabsChanged(ids) }
    }

    private var rootWithHoverObservers: some View {
        rootWithSelectionObservers
            .onChange(of: isSidebarPresented) { _, isPresented in
                sidebarPresentationChanged(isPresented)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification), perform: menuTrackingBegan)
            .onReceive(NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification), perform: menuTrackingEnded)
    }

    private var rootWithCommands: some View {
        rootWithHoverObservers
            .onReceive(NotificationCenter.default.publisher(for: .workflowsCreateProfile)) { _ in requestNewProfile() }
            .onReceive(NotificationCenter.default.publisher(for: .workflowsCreateWorkflow)) { _ in requestNewWorkflow() }
            .onReceive(NotificationCenter.default.publisher(for: .workflowsCloseContext)) { _ in closeCurrentContext() }
    }

    private func cancelDeletion() {
        uiState.deletion = nil
    }

    private func confirmDeletion(_ request: BrowserDeletionRequest) {
        switch request {
        case .profile(let id, _): store.send(.deleteProfile(id))
        case .workflow(let id, _): store.send(.deleteWorkflow(id))
        }
        uiState.deletion = nil
    }

    private func addressEditingChanged(_ isEditing: Bool) {
        store.addressIsEditing = isEditing
    }

    private func selectedTabChanged() {
        tabHover.dismiss()
        if store.tab?.url == nil && store.webViewForSelectedTab() == nil {
            focusAddressField()
        } else {
            addressFocused = false
            store.addressIsEditing = false
        }
    }

    private func workflowTabsChanged(_ ids: [UUID]) {
        if let id = tabHover.presented, !ids.contains(id) { tabHover.dismiss() }
    }

    private func sidebarPresentationChanged(_ isPresented: Bool) {
        if isPresented { tabHover.dismiss() }
    }

    private func menuTrackingBegan(_ notification: Notification) {
        workflowHover.menuDidBegin(notification)
        profileHover.menuDidBegin(notification)
        tabHover.menuDidBegin(notification)
    }

    private func menuTrackingEnded(_ notification: Notification) {
        workflowHover.menuDidEnd(notification)
        profileHover.menuDidEnd(notification)
        tabHover.menuDidEnd(notification)
    }

    private func requestNewProfile() {
        uiState.nameRequest = .createProfile
    }

    private func requestNewWorkflow() {
        if let profileID = store.profile?.id { uiState.nameRequest = .createWorkflow(profileID) }
    }

    private func closeCurrentContext() {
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

    private func resetHoverPresentation() {
        workflowHover.reset()
        profileHover.reset()
        tabHover.reset()
    }

    private var browserWorkspace: some View {
        // Only these fixed rails participate in layout. Hovering or pinning a
        // panel changes an overlay, never the center or WebViewHost's frame.
        HStack(spacing: 0) {
            workflowRail
                .frame(width: BrowserChromeLayout.railWidth)
            Divider()
            center
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            profileRail
                .frame(width: BrowserChromeLayout.railWidth)
        }
        .overlay(alignment: .topLeading) {
            if workflowHover.isPresented {
                floatingSidebar(workflowSidebar, width: 236, item: .workflows, hover: workflowHover)
                    .padding(.leading, BrowserChromeLayout.railWidth)
                    .transition(.opacity)
                    .zIndex(30)
            }
        }
        .overlay(alignment: .topTrailing) {
            if profileHover.isPresented {
                floatingSidebar(profileSidebar, width: 210, item: .profiles, hover: profileHover)
                    .padding(.trailing, BrowserChromeLayout.railWidth)
                    .transition(.opacity)
                    .zIndex(30)
            }
        }
        .animation(hoverAnimation, value: workflowHover.isPresented)
        .animation(hoverAnimation, value: profileHover.isPresented)
        .background(BrowserChromeEscapeMonitor(dismissPresented: dismissChrome))
    }

    private var hoverAnimation: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.10)
    }

    private var isSidebarPresented: Bool {
        workflowHover.isPresented || profileHover.isPresented
    }

    private func floatingSidebar<Content: View>(
        _ content: Content,
        width: CGFloat,
        item: BrowserSidebar,
        hover: BrowserHoverPresentation<BrowserSidebar>
    ) -> some View {
        content
            .frame(width: width)
            .frame(maxHeight: .infinity)
            .background(.regularMaterial)
            .background(BrowserHoverSurface { hover.overlayHover($0, item: item) })
            .overlay(alignment: item == .workflows ? .leading : .trailing) {
                Color.primary.opacity(0.10).frame(width: 1).allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(0.15), radius: 12, x: item == .workflows ? 5 : -5, y: 2)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(item == .workflows ? "Panel de workflows" : "Panel de perfiles")
    }

    private var workflowRail: some View {
        VStack(spacing: 7) {
            BrowserIconButton(
                symbol: "sidebar.left",
                label: workflowHover.pinned == .workflows ? "Cerrar workflows · ⌘⌥1" : "Mostrar y fijar workflows · ⌘⌥1",
                isSelected: workflowHover.isPresented
            ) { workflowHover.togglePin(.workflows) }
            .keyboardShortcut("1", modifiers: [.command, .option])
            .padding(.top, 7)
            Divider().padding(.horizontal, 7)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    if let profile = store.profile {
                        ForEach(profile.workflows.filter { !$0.isArchived }) { workflow in
                            BrowserRailItemButton(
                                name: workflow.name,
                                detail: workflowDetail(id: workflow.id, tabs: workflow.tabs.map(\.id)),
                                isSelected: workflow.id == store.workflow?.id
                            ) { selectWorkflow(workflow, profileID: profile.id) }
                            .contextMenu { workflowMenu(workflow, profile: profile) }
                        }
                    }
                }
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity)
            }
            if store.profile?.workflows.contains(where: \.isArchived) == true {
                BrowserIconButton(symbol: "archivebox", label: "Workflows archivados") {
                    uiState.archiveExpanded = true
                    workflowHover.pin(.workflows)
                }
            }
            BrowserIconButton(symbol: "plus", label: "Nuevo workflow", isDisabled: store.profile == nil) {
                if let id = store.profile?.id { uiState.nameRequest = .createWorkflow(id) }
            }
            .padding(.bottom, 8)
        }
        .frame(maxHeight: .infinity)
        .background(.regularMaterial)
        .background(BrowserHoverSurface { workflowHover.triggerHover($0, item: .workflows) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Workflows")
    }

    private var workflowSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Workflows")
                        .font(.system(size: 14, weight: .semibold))
                    Text(store.profile?.name ?? "Elegí un perfil")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                BrowserIconButton(symbol: "plus", label: "Nuevo workflow", isDisabled: store.profile == nil) {
                    if let id = store.profile?.id { uiState.nameRequest = .createWorkflow(id) }
                }
                BrowserIconButton(
                    symbol: workflowHover.pinned == .workflows ? "pin.fill" : "pin",
                    label: workflowHover.pinned == .workflows ? "Dejar de fijar workflows" : "Fijar panel de workflows",
                    isSelected: workflowHover.pinned == .workflows
                ) {
                    if workflowHover.pinned == .workflows { workflowHover.unpin() }
                    else { workflowHover.pin(.workflows) }
                }
                BrowserIconButton(symbol: "xmark", label: "Cerrar workflows · Esc") { workflowHover.dismiss() }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            ScrollView {
                VStack(spacing: 5) {
                    if let profile = store.profile {
                        ForEach(profile.workflows.filter { !$0.isArchived }) { workflow in
                            BrowserWorkflowRow(
                                name: workflow.name,
                                detail: workflowDetail(id: workflow.id, tabs: workflow.tabs.map(\.id)),
                                isSelected: workflow.id == store.workflow?.id
                            ) { selectWorkflow(workflow, profileID: profile.id) }
                            .contextMenu { workflowMenu(workflow, profile: profile) }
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
            .padding(13)
        }
    }

    private var profileRail: some View {
        VStack(spacing: 7) {
            BrowserIconButton(
                symbol: "sidebar.right",
                label: profileHover.pinned == .profiles ? "Cerrar perfiles · ⌘⌥2" : "Mostrar y fijar perfiles · ⌘⌥2",
                isSelected: profileHover.isPresented
            ) { profileHover.togglePin(.profiles) }
            .keyboardShortcut("2", modifiers: [.command, .option])
            .padding(.top, 7)
            Divider().padding(.horizontal, 7)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(store.state.profiles) { profile in
                        BrowserRailItemButton(
                            name: profile.name,
                            detail: profileDetail(id: profile.id, tabs: profile.workflows.flatMap { $0.tabs.map(\.id) }),
                            isSelected: profile.id == store.profile?.id,
                            isProfile: true
                        ) { selectProfile(profile) }
                        .contextMenu { profileMenu(profile) }
                    }
                }
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity)
            }
            BrowserIconButton(symbol: "person.badge.plus", label: "Nuevo perfil") {
                uiState.nameRequest = .createProfile
            }
            BrowserIconButton(symbol: "gearshape", label: "Ajustes") {
                store.showSettings = true
            }
            .padding(.bottom, 8)
        }
        .frame(maxHeight: .infinity)
        .background(.regularMaterial)
        .background(BrowserHoverSurface { profileHover.triggerHover($0, item: .profiles) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Perfiles")
    }

    private var profileSidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Perfiles")
                    .font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
                BrowserIconButton(symbol: "person.badge.plus", label: "Nuevo perfil") {
                    uiState.nameRequest = .createProfile
                }
                BrowserIconButton(
                    symbol: profileHover.pinned == .profiles ? "pin.fill" : "pin",
                    label: profileHover.pinned == .profiles ? "Dejar de fijar perfiles" : "Fijar panel de perfiles",
                    isSelected: profileHover.pinned == .profiles
                ) {
                    if profileHover.pinned == .profiles { profileHover.unpin() }
                    else { profileHover.pin(.profiles) }
                }
                BrowserIconButton(symbol: "xmark", label: "Cerrar perfiles · Esc") { profileHover.dismiss() }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            ScrollView {
                VStack(spacing: 5) {
                    ForEach(store.state.profiles) { profile in
                        BrowserProfileButton(
                            name: profile.name,
                            detail: profileDetail(id: profile.id, tabs: profile.workflows.flatMap { $0.tabs.map(\.id) }),
                            isSelected: profile.id == store.profile?.id
                        ) { selectProfile(profile) }
                        .contextMenu { profileMenu(profile) }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }
        }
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
        .overlayPreferenceValue(BrowserTabBoundsPreference.self) { anchors in
            tabPreviewOverlay(anchors)
                .animation(hoverAnimation, value: tabHover.presented)
        }
    }

    private var tabsBar: some View {
        HStack(spacing: 0) {
            ScrollViewReader { proxy in tabsScroller(proxy) }
            BrowserIconButton(symbol: "plus", label: "Nueva pestaña · ⌘T", action: createTabFromBar)
                .padding(.trailing, 6)
        }
        .frame(height: BrowserChromeLayout.tabsHeight)
        .background(.ultraThinMaterial)
    }

    private func tabsScroller(_ proxy: ScrollViewProxy) -> some View {
        tabsScrollContent
            .onAppear { scrollToTab(store.tab?.id, using: proxy) }
            .onChange(of: store.tab?.id) { _, id in scrollToTab(id, using: proxy) }
    }

    private var tabsScrollContent: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            tabItems
        }
    }

    private var tabItems: some View {
        HStack(spacing: 4) {
            if let workflow = store.workflow {
                ForEach(workflow.tabs) { tab in
                    tabButton(tab, workflow: workflow)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
    }

    private func tabButton(_ tab: BrowserTab, workflow: Workflow) -> some View {
        tabControl(tab, workflowID: workflow.id)
            .background(BrowserHoverSurface(isEnabled: !isSidebarPresented) {
                tabHover.triggerHover($0, item: tab.id)
            })
            .anchorPreference(key: BrowserTabBoundsPreference.self, value: .bounds) { (bounds: Anchor<CGRect>) -> [UUID: Anchor<CGRect>] in
                [tab.id: bounds]
            }
            .id(tab.id)
            .accessibilityAction(named: Text("Mostrar detalles")) { tabHover.pin(tab.id) }
            .contextMenu { tabContextMenu(tab, workflow: workflow) }
    }

    private func tabControl(_ tab: BrowserTab, workflowID: UUID) -> BrowserTabButton {
        BrowserTabButton(
            title: tabTitle(tab),
            detail: tabDetail(tab.id),
            isSelected: tab.id == store.tab?.id,
            isLoading: store.runtime[tab.id]?.isLoading == true,
            isPinned: tab.isPinned,
            isProtected: tab.isProtected,
            keepAlive: tab.keepAlive,
            select: { selectTab(tab.id, workflowID: workflowID) },
            close: { closeTab(tab.id) }
        )
    }

    @ViewBuilder
    private func tabContextMenu(_ tab: BrowserTab, workflow: Workflow) -> some View {
        tabRetentionActions(tab)
        Divider()
        Button("Duplicar pestaña", systemImage: "doc.on.doc") {
            store.send(.createTab(workflowID: workflow.id, url: tab.url))
        }
        tabMoveMenu(tab, workflow: workflow)
        Button("Guardar y liberar memoria", systemImage: "tray.and.arrow.down") {
            store.releaseTab(tab.id)
        }
        .disabled(tab.id == store.tab?.id || tab.isProtected || tab.keepAlive)
        Divider()
        Button("Cerrar pestaña", systemImage: "xmark") { closeTab(tab.id) }
    }

    @ViewBuilder
    private func tabRetentionActions(_ tab: BrowserTab) -> some View {
        Button(tab.isPinned ? "Desfijar pestaña" : "Fijar pestaña", systemImage: "pin") {
            store.send(.setTabPinned(tab.id, !tab.isPinned))
        }
        Button(tab.isProtected ? "Quitar protección de memoria" : "Proteger contra recarga", systemImage: "hand.raised") {
            store.send(.setTabProtected(tab.id, !tab.isProtected))
        }
        Button(tab.keepAlive ? "Permitir pausa" : "Mantener activa", systemImage: "bolt") {
            store.send(.setTabKeepAlive(tab.id, !tab.keepAlive))
        }
    }

    @ViewBuilder
    private func tabMoveMenu(_ tab: BrowserTab, workflow: Workflow) -> some View {
        let destinations: [Workflow] = tabMoveDestinations(workflow)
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

    private func tabMoveDestinations(_ workflow: Workflow) -> [Workflow] {
        guard let profile = store.profile else { return [] }
        return profile.workflows.filter { !$0.isArchived && $0.id != workflow.id }
    }

    private func tabTitle(_ tab: BrowserTab) -> String {
        store.runtime[tab.id]?.title.nonempty ?? tab.title.nonempty ?? "Nueva pestaña"
    }

    private func scrollToTab(_ id: UUID?, using proxy: ScrollViewProxy) {
        if let id { proxy.scrollTo(id, anchor: .center) }
    }

    private func selectTab(_ id: UUID, workflowID: UUID) {
        tabHover.dismiss()
        store.addressIsEditing = false
        store.send(.selectTab(workflowID: workflowID, tabID: id))
        addressFocused = false
    }

    private func closeTab(_ id: UUID) {
        tabHover.dismiss()
        store.send(.closeTab(id))
    }

    private func createTabFromBar() {
        tabHover.dismiss()
        store.addressIsEditing = false
        store.createTab()
        store.focusAddress()
    }

    @ViewBuilder
    private func tabPreviewOverlay(_ anchors: [UUID: Anchor<CGRect>]) -> some View {
        if !isSidebarPresented, let id = tabHover.presented, let anchor = anchors[id],
           let tab = store.workflow?.tabs.first(where: { $0.id == id }) {
            // This geometry reader adds no background or hit target. Only the
            // visible card handles events; the rest of the page stays usable.
            GeometryReader { geometry in
                let bounds = geometry[anchor]
                let width = min(320, geometry.size.width - 16)
                let x = min(max(8, bounds.midX - width / 2), geometry.size.width - width - 8)
                if bounds.maxX > 0 && bounds.minX < geometry.size.width - 35 {
                    BrowserTabPreview(
                        title: store.runtime[id]?.title.nonempty ?? tab.title.nonempty ?? "Nueva pestaña",
                        address: store.runtime[id]?.url ?? tab.url,
                        detail: tabDetail(id),
                        isLoading: store.runtime[id]?.isLoading == true,
                        isPinned: tab.isPinned,
                        isProtected: tab.isProtected,
                        keepAlive: tab.keepAlive,
                        dismiss: { tabHover.dismiss() }
                    )
                    .frame(width: width)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(BrowserHoverSurface { tabHover.overlayHover($0, item: id) })
                    .offset(x: x, y: BrowserChromeLayout.tabsHeight - 1)
                    .id(id)
                    .transition(.opacity)
                    .zIndex(20)
                }
            }
        }
    }

    private var navigationControls: some View {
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
            BrowserIconButton(
                symbol: "house",
                label: "Inicio · ⇧⌘H",
                isDisabled: store.workflow == nil || store.isPersistenceBlocked,
                action: store.openStartPage
            )
        }
    }

    private var navigationBar: some View {
        HStack(spacing: 8) {
            navigationControls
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
            .padding(.vertical, 5)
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
                    .frame(width: 28, height: 28)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Opciones de página")
            .accessibilityLabel("Opciones de página")
        }
        .padding(.horizontal, 8)
        .frame(height: BrowserChromeLayout.navigationHeight)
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
            .id(tab.id)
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
        .padding(.horizontal, 10)
        .frame(height: 22)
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

    private func selectWorkflow(_ workflow: Workflow, profileID: UUID) {
        store.addressIsEditing = false
        store.send(.selectWorkflow(profileID: profileID, workflowID: workflow.id))
        addressFocused = false
    }

    private func selectProfile(_ profile: BrowserProfile) {
        store.addressIsEditing = false
        store.send(.selectProfile(profile.id))
        addressFocused = false
    }

    @ViewBuilder
    private func workflowMenu(_ workflow: Workflow, profile: BrowserProfile) -> some View {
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

    @ViewBuilder
    private func profileMenu(_ profile: BrowserProfile) -> some View {
        Button("Renombrar…", systemImage: "pencil") {
            uiState.nameRequest = .renameProfile(profile.id, profile.name)
        }
        Button("Eliminar perfil…", systemImage: "trash", role: .destructive) {
            uiState.deletion = .profile(profile.id, profile.name)
        }
        .disabled(store.state.profiles.count <= 1)
    }

    private func dismissChrome() -> Bool {
        guard !store.showSettings, uiState.nameRequest == nil, uiState.deletion == nil,
              !workflowHover.isTrackingMenu, !profileHover.isTrackingMenu, !tabHover.isTrackingMenu,
              workflowHover.isPresented || profileHover.isPresented || tabHover.isPresented else { return false }
        workflowHover.dismiss()
        profileHover.dismiss()
        tabHover.dismiss()
        return true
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

private enum BrowserChromeLayout {
    static let railWidth: CGFloat = 48
    static let tabsHeight: CGFloat = 34
    static let navigationHeight: CGFloat = 40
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
