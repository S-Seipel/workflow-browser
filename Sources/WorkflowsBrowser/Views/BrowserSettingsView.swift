#if os(macOS)
import AppKit
import Combine
import SwiftUI
import WorkflowsCore

@MainActor
struct BrowserSettingsView: View {
    @ObservedObject var store: BrowserStore
    @ObservedObject var updater: BrowserUpdater
    @Environment(\.dismiss) private var dismiss
    @StateObject private var uiState = BrowserSettingsUIState()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Ajustes")
                        .font(.title2.weight(.semibold))
                    Text("Workflow Browser")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Listo") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(22)
            if let message = store.banner {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.indigo)
                    Text(message)
                        .font(.caption)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    BrowserIconButton(symbol: "xmark", label: "Cerrar aviso") {
                        store.banner = nil
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.indigo.opacity(0.07))
            }
            TabView(selection: $uiState.selectedSection) {
                browsingSettings
                    .tabItem { Label("Navegación", systemImage: "globe") }
                    .tag(0)
                accountSettings
                    .tabItem { Label("Cuentas", systemImage: "person.crop.circle") }
                    .tag(1)
                dataSettings
                    .tabItem { Label("Datos", systemImage: "externaldrive") }
                    .tag(2)
                updateSettings
                    .tabItem { Label("Actualizaciones", systemImage: "arrow.down.circle") }
                    .tag(3)
            }
            .padding(.horizontal, 17)
            .padding(.bottom, 18)
        }
        .frame(width: 640, height: 570)
        .tint(.indigo)
    }

    private var browsingSettings: some View {
        Form {
            Section {
                Picker("Pestañas inactivas en memoria", selection: Binding(
                    get: { store.state.settings.retainedTabCount },
                    set: { value in
                        var settings = store.state.settings
                        settings.retainedTabCount = value
                        store.send(.setSettings(settings))
                    }
                )) {
                    ForEach([1, 2, 3, 4, 5, 8], id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                Text("Objetivo de retención del modo equilibrado, además de la pestaña actual. Las páginas protegidas o que deben seguir activas quedan fuera de este límite.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("En pausa: conserva la página en memoria. Guardada: se recarga al volver.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Rendimiento")
            }
            Section {
                Toggle("Activar bloqueo de contenido", isOn: Binding(
                    get: { store.state.settings.blockingEnabled },
                    set: { value in
                        var settings = store.state.settings
                        settings.blockingEnabled = value
                        store.send(.setSettings(settings))
                    }
                ))
                Text("Podés permitir el contenido de un sitio desde el menú de su página.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if store.state.settings.allowedHosts.isEmpty {
                    Text("Sin excepciones por sitio.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.state.settings.allowedHosts, id: \.self) { host in
                        HStack {
                            Text(host).font(.callout)
                            Spacer()
                            Button("Quitar excepción") {
                                var settings = store.state.settings
                                settings.allowedHosts.removeAll { $0 == host }
                                store.send(.setSettings(settings))
                            }
                            .controlSize(.small)
                        }
                    }
                }
            } header: {
                Text("Bloqueo")
            }
            appearanceSettings
        }
        .formStyle(.grouped)
    }

    private var appearanceSettings: some View {
        Section {
            LabeledContent("Interfaz", value: "Del sistema")
            Toggle("Google en modo oscuro", isOn: Binding(
                get: { store.state.settings.googleSearchDarkEnabled },
                set: { value in
                    var settings = store.state.settings
                    settings.googleSearchDarkEnabled = value
                    store.send(.setSettings(settings))
                }
            ))
            Text("Fondo oscuro en las búsquedas de Google. Las fotos y los videos conservan sus colores.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("Apariencia")
        }
    }

    private var accountSettings: some View {
        Form {
            Section {
                Text("Los perfiles mantienen datos y sesiones de sitios separados. Los workflows de un mismo perfil comparten sus cuentas.")
                    .font(.callout)
                Text("Agregar cuentas de Google sucede en la página de Google dentro del perfil elegido.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Perfiles y cuentas")
            }
            Section {
                HStack {
                    Text("Apple Passwords")
                    Spacer()
                    Text("Acceso al gestor")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Text("El botón abre Contraseñas de macOS. Esta versión no incorpora autocompletado integrado.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Abrir contraseñas de macOS") { store.openPasswordsApp() }
            } header: {
                Text("Contraseñas")
            }
            Section {
                Toggle("Permitir inspección web", isOn: Binding(
                    get: { store.state.settings.inspectorEnabled },
                    set: { value in
                        var settings = store.state.settings
                        settings.inspectorEnabled = value
                        store.send(.setSettings(settings))
                    }
                ))
                Text("Herramientas de WebKit para inspeccionar páginas. Las extensiones de Chrome no están incluidas.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Cómo abrir el inspector…") { store.openInspectorHelp() }
            } header: {
                Text("Desarrollo")
            }
        }
        .formStyle(.grouped)
    }

    private var dataSettings: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 9) {
                Button("Exportar organización…") { store.exportWorkspace() }
                Button("Importar organización…") { store.importWorkspace() }
                Spacer()
            }
            Text("La organización contiene nombres, direcciones y preferencias. No es una copia de tus sesiones web ni de tus contraseñas.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 9) {
                Button("Mostrar carpeta de datos") { store.revealDataFolder() }
                Button("Restaurar copia de seguridad…") { store.restoreBackup() }
            }
            Divider()
            HStack {
                Text("Diagnóstico local")
                    .font(.callout.weight(.medium))
                Spacer()
                Button("Copiar") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(store.diagnosticsText, forType: .string)
                }
                .controlSize(.small)
            }
            ScrollView {
                Text(store.diagnosticsText)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(20)
    }

    private var updateSettings: some View {
        Form {
            Section {
                LabeledContent("Workflow Browser", value: updater.versionSummary)
                Text(updater.statusMessage)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                Button("Buscar actualizaciones…") { updater.checkForUpdates() }
                    .disabled(!updater.canCheckForUpdates)
            } header: {
                Text("Versiones publicadas")
            }
            Section {
                Toggle("Buscar actualizaciones automáticamente", isOn: Binding(
                    get: { updater.automaticallyChecksForUpdates },
                    set: { updater.setAutomaticallyChecksForUpdates($0) }
                ))
                .disabled(!updater.isConfigured)
                Toggle("Descargar e instalar automáticamente", isOn: Binding(
                    get: { updater.automaticallyDownloadsUpdates },
                    set: { updater.setAutomaticallyDownloadsUpdates($0) }
                ))
                .disabled(!updater.isConfigured || !updater.allowsAutomaticUpdates)
                Text("Con la instalación automática desactivada, elegís cuándo instalar desde el aviso de actualización.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Preferencias")
            }
            Section {
                if let lastCheck = updater.lastCheckDate {
                    LabeledContent("Última búsqueda") {
                        Text(lastCheck.formatted(date: .abbreviated, time: .shortened))
                    }
                } else {
                    Text("Todavía no se realizó una búsqueda.")
                        .foregroundStyle(.secondary)
                }
                if let feedURL = updater.feedURL {
                    LabeledContent("Origen", value: feedURL.host ?? "Canal configurado")
                    Text("La app exige firmas válidas para el canal y las actualizaciones.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Comprobación")
            }
        }
        .formStyle(.grouped)
    }
}

@MainActor
private final class BrowserSettingsUIState: ObservableObject {
    @Published var selectedSection = 0
}
#endif
