#if os(macOS)
import AppKit
import SwiftUI

/// Ask before the window disappears, not only when the application terminates.
/// The original SwiftUI window delegate continues receiving its other events.
@MainActor
struct WindowCloseBridge: NSViewRepresentable {
    let store: BrowserStore

    func makeCoordinator() -> WindowDelegateProxy { WindowDelegateProxy(store: store) }

    func makeNSView(context: Context) -> WindowProbe {
        let probe = WindowProbe()
        probe.onWindowChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        return probe
    }

    func updateNSView(_ nsView: WindowProbe, context: Context) {
        context.coordinator.attach(to: nsView.window)
    }

    static func dismantleNSView(_ nsView: WindowProbe, coordinator: WindowDelegateProxy) {
        coordinator.detach()
        nsView.onWindowChange = nil
    }
}

@MainActor
final class WindowProbe: NSView {
    var onWindowChange: ((NSWindow?) -> Void)?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onWindowChange?(window)
    }
}

final class WindowDelegateProxy: NSObject {
    private weak var store: BrowserStore?
    private weak var observedWindow: NSWindow?
    private weak var originalDelegate: (any NSObjectProtocol)?

    init(store: BrowserStore) { self.store = store }

    @MainActor
    func attach(to window: NSWindow?) {
        guard let window else { return }
        if window.delegate === self { return }
        detach()
        observedWindow = window
        originalDelegate = window.delegate
        window.delegate = self
    }

    @MainActor
    func detach() {
        if let window = observedWindow, window.delegate === self {
            window.delegate = originalDelegate as? any NSWindowDelegate
        }
        observedWindow = nil
        originalDelegate = nil
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (originalDelegate?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if originalDelegate?.responds(to: aSelector) == true { return originalDelegate }
        return super.forwardingTarget(for: aSelector)
    }
}

extension WindowDelegateProxy: NSWindowDelegate {
    @MainActor
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if let original = originalDelegate as? any NSWindowDelegate,
           original.windowShouldClose?(sender) == false { return false }
        return store?.confirmTermination() ?? true
    }

    @MainActor
    func windowWillClose(_ notification: Notification) {
        store?.flushPersistence()
        (originalDelegate as? any NSWindowDelegate)?.windowWillClose?(notification)
    }
}
#endif
