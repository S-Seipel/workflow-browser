#if os(macOS)
import AppKit
import Combine
import SwiftUI

enum BrowserSidebar: Hashable {
    case workflows
    case profiles
}

/// Presentation changes never participate in the page's layout. A trigger and
/// its visible overlay share one controller, so crossing their edge is safe.
@MainActor
final class BrowserHoverPresentation<Item: Hashable>: ObservableObject {
    @Published private(set) var presented: Item?
    @Published private(set) var pinned: Item?

    private var hoveredTrigger: Item?
    private var hoveredOverlay: Item?
    private var suppressedTrigger: Item?
    private var trackingMenus: Set<ObjectIdentifier> = []
    private var openingTask: Task<Void, Never>?
    private var closingTask: Task<Void, Never>?

    var isPresented: Bool { presented != nil }
    var isTrackingMenu: Bool { !trackingMenus.isEmpty }

    func triggerHover(_ inside: Bool, item: Item) {
        if inside {
            hoveredTrigger = item
            cancelClosing()
            scheduleOpening(item)
        } else {
            // AppKit does not guarantee exit-before-entry between neighbors.
            if suppressedTrigger == item { suppressedTrigger = nil }
            guard hoveredTrigger == item else { return }
            hoveredTrigger = nil
            cancelOpening()
            scheduleClosing()
        }
    }

    func overlayHover(_ inside: Bool, item: Item) {
        if inside {
            hoveredOverlay = item
            cancelClosing()
        } else if hoveredOverlay == item {
            hoveredOverlay = nil
            scheduleClosing()
        }
    }

    func pin(_ item: Item) {
        cancelPending()
        suppressedTrigger = nil
        pinned = item
        presented = item
    }

    func togglePin(_ item: Item) {
        if pinned == item {
            dismiss()
        } else {
            pin(item)
        }
    }

    func unpin() {
        pinned = nil
        scheduleClosing()
    }

    func dismiss() {
        cancelPending()
        // Keep an explicit close closed until the pointer leaves its trigger.
        // The rails stay visible while a panel opens, so this is a real exit,
        // not a synthetic exit caused by replacing the trigger with the panel.
        suppressedTrigger = hoveredTrigger
        hoveredOverlay = nil
        pinned = nil
        presented = nil
    }

    func reset() {
        dismiss()
        hoveredTrigger = nil
        suppressedTrigger = nil
        trackingMenus.removeAll()
    }

    func menuDidBegin(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu else { return }
        trackingMenus.insert(ObjectIdentifier(menu))
        cancelPending()
    }

    func menuDidEnd(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu else { return }
        trackingMenus.remove(ObjectIdentifier(menu))
        guard trackingMenus.isEmpty else { return }
        if let hoveredTrigger { scheduleOpening(hoveredTrigger) }
        scheduleClosing()
    }

    private var isHovered: Bool {
        guard let presented else { return false }
        return hoveredTrigger == presented || hoveredOverlay == presented
    }

    private func scheduleOpening(_ item: Item) {
        guard pinned == nil, !isTrackingMenu, suppressedTrigger != item else { return }
        cancelOpening()
        guard presented != item else { return }
        openingTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: 120_000_000) }
            catch { return }
            guard let self, !Task.isCancelled,
                  self.hoveredTrigger == item,
                  self.suppressedTrigger != item,
                  self.pinned == nil, !self.isTrackingMenu else { return }
            self.openingTask = nil
            self.cancelClosing()
            self.presented = item
        }
    }

    private func scheduleClosing() {
        cancelClosing()
        guard presented != nil, pinned == nil, !isHovered, !isTrackingMenu else { return }
        closingTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(nanoseconds: 200_000_000) }
            catch { return }
            guard let self, !Task.isCancelled,
                  self.pinned == nil, !self.isHovered, !self.isTrackingMenu else { return }
            self.closingTask = nil
            self.presented = nil
        }
    }

    private func cancelOpening() {
        openingTask?.cancel()
        openingTask = nil
    }

    private func cancelClosing() {
        closingTask?.cancel()
        closingTask = nil
    }

    private func cancelPending() {
        cancelOpening()
        cancelClosing()
    }

    deinit {
        openingTask?.cancel()
        closingTask?.cancel()
    }
}

/// A tracking area behind a visible rail, tab, or panel. It never accepts mouse
/// hits or first-responder status. Rechecking after a native menu closes avoids
/// stale hover when AppKit's menu tracking loop consumed mouse-exit events.
@MainActor
struct BrowserHoverSurface: NSViewRepresentable {
    var isEnabled = true
    let hoverChanged: (Bool) -> Void

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.hoverChanged = hoverChanged
        view.isEnabled = isEnabled
        return view
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.hoverChanged = hoverChanged
        view.isEnabled = isEnabled
    }

    static func dismantleNSView(_ view: TrackingView, coordinator: Void) {
        view.invalidate()
    }

    final class TrackingView: NSView {
        var hoverChanged: ((Bool) -> Void)?
        var isEnabled = true {
            didSet {
                if oldValue != isEnabled { refreshAfterLayout() }
            }
        }
        private var hoverArea: NSTrackingArea?
        private var menuObserver: NSObjectProtocol?
        private var pointerInside = false
        private var invalidated = false

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            menuObserver = NotificationCenter.default.addObserver(
                forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.refreshAfterLayout() }
            }
        }

        required init?(coder: NSCoder) { return nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override var acceptsFirstResponder: Bool { false }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let hoverArea { removeTrackingArea(hoverArea) }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            hoverArea = area
            refreshAfterLayout()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            refreshAfterLayout()
        }

        override func mouseEntered(with event: NSEvent) { setHover(isEnabled) }
        override func mouseExited(with event: NSEvent) { setHover(false) }

        private func refreshAfterLayout() {
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.invalidated else { return }
                guard self.isEnabled, let window = self.window, window.isKeyWindow,
                      !self.isHiddenOrHasHiddenAncestor else {
                    self.setHover(false)
                    return
                }
                let point = self.convert(window.mouseLocationOutsideOfEventStream, from: nil)
                self.setHover(self.visibleRect.contains(point))
            }
        }

        private func setHover(_ inside: Bool) {
            guard !invalidated, pointerInside != inside else { return }
            pointerInside = inside
            hoverChanged?(inside)
        }

        func invalidate() {
            invalidated = true
            if let menuObserver {
                NotificationCenter.default.removeObserver(menuObserver)
                self.menuObserver = nil
            }
            if pointerInside, let hoverChanged {
                DispatchQueue.main.async { hoverChanged(false) }
            }
            self.hoverChanged = nil
        }

        deinit {
            if let menuObserver { NotificationCenter.default.removeObserver(menuObserver) }
        }
    }
}

/// Escape also works while WKWebView owns focus. Other keys, other windows,
/// sheets, and Escape without a visible overlay retain their normal behavior.
@MainActor
struct BrowserChromeEscapeMonitor: NSViewRepresentable {
    let dismissPresented: () -> Bool

    func makeNSView(context: Context) -> EventView {
        let view = EventView()
        view.dismissPresented = dismissPresented
        return view
    }

    func updateNSView(_ view: EventView, context: Context) {
        view.dismissPresented = dismissPresented
    }

    static func dismantleNSView(_ view: EventView, coordinator: Void) {
        view.removeMonitor()
        view.dismissPresented = nil
    }

    final class EventView: NSView {
        var dismissPresented: (() -> Bool)?
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override var acceptsFirstResponder: Bool { false }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                // AppKit invokes local event monitors on the main thread. The
                // synchronous return preserves normal key delivery when idle.
                let shouldDismiss = MainActor.assumeIsolated {
                    guard let self, let window = self.window,
                          event.window === window, window.attachedSheet == nil,
                          event.keyCode == 53,
                          event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return false }
                    return self.dismissPresented?() == true
                }
                return shouldDismiss ? nil : event
            }
        }

        func removeMonitor() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}

struct BrowserTabBoundsPreference: PreferenceKey {
    static var defaultValue: [UUID: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [UUID: Anchor<CGRect>], nextValue: () -> [UUID: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
#endif
