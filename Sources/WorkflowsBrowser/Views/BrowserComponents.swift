#if os(macOS)
import AppKit
import Combine
import SwiftUI

@MainActor
struct BrowserIconButton: View {
    let symbol: String
    let label: String
    var isSelected = false
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isSelected ? Color.indigo : Color.primary)
                .frame(width: 29, height: 29)
                .background(isSelected ? Color.indigo.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1)
        .help(label)
        .accessibilityLabel(label)
    }
}

@MainActor
struct BrowserRailItemButton: View {
    let name: String
    let detail: String
    let isSelected: Bool
    var isProfile = false
    let action: () -> Void

    private var initials: String {
        let words = name.split(whereSeparator: { $0.isWhitespace })
        if words.count == 1 { return String(words[0].prefix(2)).uppercased() }
        return String(words.prefix(2).compactMap(\.first)).uppercased()
    }

    var body: some View {
        Button(action: action) {
            Text(initials.isEmpty ? (isProfile ? "P" : "W") : initials)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(isSelected ? Color.white : Color.secondary)
                .frame(width: 34, height: 32)
                .background(
                    isSelected ? Color.indigo : Color.secondary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: isProfile ? 10 : 6)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(name)\n\(detail)")
        .accessibilityLabel("\(isProfile ? "Perfil" : "Workflow") \(name), \(detail)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

@MainActor
struct BrowserWorkflowRow: View {
    let name: String
    let detail: String
    let isSelected: Bool
    var isArchived = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isArchived ? "archivebox" : "rectangle.stack")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isSelected ? Color.indigo : Color.secondary)
                    .frame(width: 18)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(isSelected ? Color.indigo : Color.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.indigo.opacity(0.11) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel("\(name), \(detail)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

@MainActor
struct BrowserProfileButton: View {
    let name: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void

    private var initials: String {
        let words = name.split(whereSeparator: { $0.isWhitespace })
        return String(words.prefix(2).compactMap(\.first)).uppercased()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(initials.isEmpty ? "P" : initials)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .frame(width: 32, height: 32)
                    .background(isSelected ? Color.indigo : Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(2)
                    Text(detail)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.indigo.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel("\(name), \(detail)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

@MainActor
struct BrowserTabButton: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let isLoading: Bool
    let isPinned: Bool
    let isProtected: Bool
    let keepAlive: Bool
    let select: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: select) {
                HStack(spacing: 5) {
                    if isLoading {
                        ProgressView()
                            .controlSize(.mini)
                            .frame(width: 13, height: 13)
                    } else {
                        Image(systemName: isPinned ? "pin.fill" : "globe")
                            .font(.system(size: 11))
                            .foregroundStyle(isSelected ? Color.indigo : Color.secondary)
                            .frame(width: 13)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if keepAlive || isProtected {
                        Image(systemName: keepAlive ? "bolt.fill" : "hand.raised.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(keepAlive ? Color.teal : Color.secondary)
                    }
                }
                .padding(.leading, 8)
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title), \(detail)")
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Cerrar pestaña")
            .accessibilityLabel("Cerrar \(title)")
        }
        .frame(width: isPinned ? 112 : 156, height: 28)
        .background(isSelected ? Color(nsColor: .controlBackgroundColor) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isSelected ? Color.primary.opacity(0.06) : Color.clear, lineWidth: 1)
        }
        .help("\(title)\n\(detail)")
    }
}

@MainActor
struct BrowserTabPreview: View {
    let title: String
    let address: String?
    let detail: String
    let isLoading: Bool
    let isPinned: Bool
    let isProtected: Bool
    let keepAlive: Bool
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 8) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                BrowserIconButton(symbol: "xmark", label: "Cerrar detalles · Esc", action: dismiss)
            }
            if let address, !address.isEmpty {
                Text(address)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Label(isLoading ? "Cargando…" : detail, systemImage: isLoading ? "arrow.triangle.2.circlepath" : "circle.dotted")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            if isPinned {
                Label("Fijada", systemImage: "pin.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            if isProtected {
                Label("Protegida contra recarga", systemImage: "hand.raised.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            if keepAlive {
                Label("Se mantiene activa", systemImage: "bolt.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.teal)
            }
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.16), radius: 12, x: 0, y: 5)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Detalles de la pestaña")
    }
}

@MainActor
private final class BrowserNameEditorState: ObservableObject {
    @Published var name: String

    init(initialValue: String) {
        name = initialValue
    }
}

@MainActor
struct BrowserNameEditor: View {
    let title: String
    let prompt: String
    let submitLabel: String
    let submit: (String) -> Void
    @StateObject private var uiState: BrowserNameEditorState
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    init(title: String, prompt: String, initialValue: String = "", submitLabel: String = "Guardar", submit: @escaping (String) -> Void) {
        self.title = title
        self.prompt = prompt
        self.submitLabel = submitLabel
        self.submit = submit
        _uiState = StateObject(wrappedValue: BrowserNameEditorState(initialValue: initialValue))
    }

    private var cleanName: String { uiState.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(.title3.weight(.semibold))
            Text(prompt)
                .font(.callout)
                .foregroundStyle(.secondary)
            TextField("Nombre", text: $uiState.name)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(save)
                .accessibilityLabel("Nombre")
            HStack {
                Spacer()
                Button("Cancelar", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(submitLabel, action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(cleanName.isEmpty)
            }
        }
        .padding(25)
        .frame(width: 380)
        .onAppear { focused = true }
    }

    private func save() {
        guard !cleanName.isEmpty else { return }
        submit(String(cleanName.prefix(100)))
        dismiss()
    }
}

@MainActor
struct BrowserNewTabView: View {
    let profile: String
    let workflow: String
    let navigate: (String) -> Void
    let focusAddress: () -> Void

    private let destinations: [(name: String, symbol: String, url: String)] = [
        ("Google", "magnifyingglass", "https://www.google.com"),
        ("Gmail", "envelope", "https://mail.google.com"),
        ("YouTube", "play.rectangle", "https://www.youtube.com"),
        ("ChatGPT", "bubble.left.and.bubble.right", "https://chatgpt.com"),
        ("LinkedIn", "person.2", "https://www.linkedin.com"),
        ("GitHub", "chevron.left.forwardslash.chevron.right", "https://github.com")
    ]

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 8) {
                        Image(systemName: "rectangle.stack")
                            .foregroundStyle(.indigo)
                        Text("\(profile) / \(workflow)")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Un espacio para concentrarte.")
                            .font(.system(size: 29, weight: .medium))
                            .tracking(-0.8)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Abrí una página o escribí una dirección con ⌘L.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                        ForEach(destinations, id: \.name) { destination in
                            Button {
                                navigate(destination.url)
                            } label: {
                                HStack(spacing: 11) {
                                    Image(systemName: destination.symbol)
                                        .font(.system(size: 16))
                                        .foregroundStyle(.indigo)
                                        .frame(width: 23)
                                    Text(destination.name)
                                        .font(.system(size: 13, weight: .medium))
                                    Spacer(minLength: 0)
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(15)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 11))
                                .contentShape(RoundedRectangle(cornerRadius: 11))
                            }
                            .buttonStyle(.plain)
                            .help(destination.url)
                        }
                    }
                    Button(action: focusAddress) {
                        Label("Abrir una dirección local o cualquier otra web", systemImage: "terminal")
                            .font(.callout)
                    }
                    .buttonStyle(.link)
                }
                .padding(36)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .center)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

@MainActor
struct BrowserNavigationErrorView: View {
    let message: String
    let retry: () -> Void
    let editAddress: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "network.slash")
                .font(.system(size: 29, weight: .light))
                .foregroundStyle(.secondary)
            Text("No pudimos abrir esta página")
                .font(.title3.weight(.medium))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .frame(maxWidth: 440)
            HStack(spacing: 10) {
                Button("Editar dirección", action: editAddress)
                Button("Reintentar", action: retry)
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
            }
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}
#endif
