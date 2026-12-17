#if os(macOS)
import AppKit
import Combine
import SwiftUI

@MainActor
struct BrowserNewTabView: View {
    let profile: String
    let workflow: String
    let navigate: (String) -> Void
    let focusAddress: () -> Void

    @StateObject private var uiState = BrowserStartPageState()
    @FocusState private var searchFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            ScrollView(.vertical) {
                startContent
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollIndicators(.hidden)
        }
        .background(StartPagePalette.background)
        .environment(\.colorScheme, .dark)
        .tint(StartPagePalette.accent)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inicio de \(profile), workflow \(workflow)")
    }

    private var startContent: some View {
        VStack(spacing: 28) {
            StartPageBrand()
            searchArea
            quickLinks
            workspaceContext
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 28)
        .padding(.vertical, 44)
    }

    private var searchArea: some View {
        VStack(spacing: 12) {
            searchField
            Button(action: focusAddress) {
                Text("Buscá con Google o abrí una dirección · ⌘L")
                    .font(.system(size: 11))
                    .foregroundStyle(StartPagePalette.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .buttonStyle(.plain)
            .help("Enfocar la barra de direcciones · ⌘L")
            .accessibilityLabel("Enfocar la barra de direcciones. Atajo Comando L.")
        }
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(StartPagePalette.secondaryText)
                .accessibilityHidden(true)
            queryField
            submitButton
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(StartPagePalette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(searchFocused ? StartPagePalette.accent : StartPagePalette.border, lineWidth: 1)
        }
    }

    private var queryField: some View {
        TextField(
            "Buscar o escribir una dirección",
            text: $uiState.query,
            prompt: Text("Buscar o escribir una dirección")
                .foregroundStyle(StartPagePalette.secondaryText)
        )
        .textFieldStyle(.plain)
        .font(.system(size: 15))
        .foregroundStyle(StartPagePalette.primaryText)
        .disableAutocorrection(true)
        .focused($searchFocused)
        .onSubmit(submitQuery)
        .accessibilityLabel("Buscar o escribir una dirección")
    }

    private var submitButton: some View {
        Button(action: submitQuery) {
            Image(systemName: "arrow.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(uiState.hasQuery ? StartPagePalette.primaryText : StartPagePalette.secondaryText)
                .frame(width: 32, height: 32)
                .background(Color.white.opacity(uiState.hasQuery ? 0.09 : 0.03), in: RoundedRectangle(cornerRadius: 9))
                .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .disabled(!uiState.hasQuery)
        .help("Buscar o abrir dirección")
        .accessibilityLabel("Buscar o abrir dirección")
    }

    private var quickLinks: some View {
        LazyVGrid(columns: shortcutColumns, spacing: 14) {
            ForEach(StartPageDestination.defaults) { destination in
                shortcut(destination)
            }
        }
        .frame(maxWidth: 478)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Accesos rápidos")
    }

    private var shortcutColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 72, maximum: 86), spacing: 12)]
    }

    private func shortcut(_ destination: StartPageDestination) -> some View {
        Button { navigate(destination.url) } label: {
            StartPageShortcutLabel(destination: destination)
        }
        .buttonStyle(StartPageShortcutStyle(isHovered: uiState.hoveredShortcut == destination.id))
        .onHover { inside in shortcutHoverChanged(inside, id: destination.id) }
        .help(destination.url)
        .accessibilityLabel("Abrir \(destination.name)")
    }

    private var workspaceContext: some View {
        Text("\(profile)  /  \(workflow)")
            .font(.system(size: 11))
            .foregroundStyle(StartPagePalette.secondaryText)
            .lineLimit(1)
            .truncationMode(.middle)
            .accessibilityLabel("Perfil \(profile), workflow \(workflow)")
    }

    private func submitQuery() {
        let query = uiState.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        navigate(query)
    }

    private func shortcutHoverChanged(_ inside: Bool, id: String) {
        if inside {
            uiState.hoveredShortcut = id
        } else if uiState.hoveredShortcut == id {
            uiState.hoveredShortcut = nil
        }
    }
}

@MainActor
private final class BrowserStartPageState: ObservableObject {
    @Published var query = ""
    @Published var hoveredShortcut: String?

    var hasQuery: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

@MainActor
private struct StartPageBrand: View {
    private let icon = NSImage(named: NSImage.applicationIconName)

    var body: some View {
        VStack(spacing: 12) {
            brandIcon
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)
            Text("Workflow Browser")
                .font(.system(size: 22, weight: .medium))
                .tracking(-0.5)
                .foregroundStyle(StartPagePalette.primaryText)
                .accessibilityAddTraits(.isHeader)
        }
    }

    @ViewBuilder
    private var brandIcon: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
        } else {
            Text("W")
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .foregroundStyle(StartPagePalette.accent)
        }
    }
}

private struct StartPageDestination: Identifiable, Sendable {
    let name: String
    let symbol: String
    let url: String

    var id: String { name }

    static let defaults: [StartPageDestination] = [
        .init(name: "GitHub", symbol: "chevron.left.forwardslash.chevron.right", url: "https://github.com/"),
        .init(name: "ChatGPT", symbol: "bubble.left.and.bubble.right", url: "https://chatgpt.com/"),
        .init(name: "Gmail", symbol: "envelope", url: "https://mail.google.com/"),
        .init(name: "LinkedIn", symbol: "person.2", url: "https://www.linkedin.com/"),
        .init(name: "YouTube", symbol: "play.rectangle", url: "https://www.youtube.com/")
    ]
}

@MainActor
private struct StartPageShortcutLabel: View {
    let destination: StartPageDestination

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: destination.symbol)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(StartPagePalette.primaryText)
                .frame(width: 44, height: 44)
                .background(StartPagePalette.surface, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            Text(destination.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(StartPagePalette.secondaryText)
                .lineLimit(1)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct StartPageShortcutStyle: ButtonStyle {
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                Color.white.opacity(configuration.isPressed ? 0.08 : (isHovered ? 0.04 : 0)),
                in: RoundedRectangle(cornerRadius: 14)
            )
    }
}

private enum StartPagePalette {
    static let background = Color(red: 11.0 / 255.0, green: 12.0 / 255.0, blue: 15.0 / 255.0)
    static let surface = Color(red: 22.0 / 255.0, green: 24.0 / 255.0, blue: 29.0 / 255.0)
    static let primaryText = Color(red: 235.0 / 255.0, green: 237.0 / 255.0, blue: 243.0 / 255.0)
    static let secondaryText = Color(red: 154.0 / 255.0, green: 160.0 / 255.0, blue: 174.0 / 255.0)
    static let border = Color.white.opacity(0.11)
    static let accent = Color(red: 126.0 / 255.0, green: 152.0 / 255.0, blue: 239.0 / 255.0)
}
#endif
