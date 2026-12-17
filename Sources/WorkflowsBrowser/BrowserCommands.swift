#if os(macOS)
import AppKit
import SwiftUI
import WorkflowsCore

extension Notification.Name {
    static let workflowsCreateProfile = Notification.Name("WorkflowsBrowser.createProfile")
    static let workflowsCreateWorkflow = Notification.Name("WorkflowsBrowser.createWorkflow")
    static let workflowsCloseContext = Notification.Name("WorkflowsBrowser.closeContext")
}

@MainActor
struct BrowserCommands: Commands {
    @ObservedObject var store: BrowserStore
    @ObservedObject var updater: BrowserUpdater

    private var runtime: TabRuntimeInfo? {
        guard let id = store.tab?.id else { return nil }
        return store.runtime[id]
    }

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Buscar actualizaciones…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }
        CommandGroup(replacing: .newItem) {
            Button("Nueva pestaña") {
                store.addressIsEditing = false
                store.createTab()
                store.focusAddress()
            }
            .keyboardShortcut("t", modifiers: .command)
        }
        CommandGroup(replacing: .saveItem) {
            Button(store.showSettings ? "Cerrar ajustes" : "Cerrar pestaña") {
                NotificationCenter.default.post(name: .workflowsCloseContext, object: nil)
            }
                .keyboardShortcut("w", modifiers: .command)
                .disabled(store.tab == nil && !store.showSettings)
            Button("Reabrir última pestaña") { store.reopenClosedTab() }
                .keyboardShortcut("t", modifiers: [.command, .shift])
            Button("Cerrar ventana") { NSApp.keyWindow?.performClose(nil) }
                .keyboardShortcut("w", modifiers: [.command, .shift])
            Divider()
            Button("Exportar organización…") { store.exportWorkspace() }
            Button("Importar organización…") { store.importWorkspace() }
        }
        CommandGroup(replacing: .appSettings) {
            Button("Ajustes…") { store.showSettings = true }
                .keyboardShortcut(",", modifiers: .command)
        }
        CommandMenu("Navegación") {
            Button("Ir a dirección") { store.focusAddress() }
                .keyboardShortcut("l", modifiers: .command)
            Button("Inicio") { store.openStartPage() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(store.workflow == nil || store.isPersistenceBlocked)
            Divider()
            Button("Atrás") { store.goBack() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(runtime?.canGoBack != true)
            Button("Adelante") { store.goForward() }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(runtime?.canGoForward != true)
            Button("Recargar") { store.reload() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.tab?.url == nil && runtime?.url == nil && runtime?.isLoading != true)
            Button("Detener carga") { store.stop() }
                .disabled(runtime?.isLoading != true)
            Divider()
            Button("Inspector web…") { store.openInspectorHelp() }
                .keyboardShortcut("i", modifiers: [.command, .option])
        }
        CommandMenu("Workflows") {
            Button("Nuevo workflow…") {
                NotificationCenter.default.post(name: .workflowsCreateWorkflow, object: nil)
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(store.profile == nil)
            Button("Nuevo perfil…") {
                NotificationCenter.default.post(name: .workflowsCreateProfile, object: nil)
            }
            Divider()
            Button("Liberar pestañas inactivas") { store.pauseCurrentWorkflow() }
                .disabled(store.workflow == nil)
            if let tab = store.tab {
                Button(tab.keepAlive ? "Permitir pausa de la pestaña" : "Mantener pestaña activa") {
                    store.send(.setTabKeepAlive(tab.id, !tab.keepAlive))
                }
            }
        }
    }
}
#endif
