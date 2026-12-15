#if os(macOS)
import AppKit
import SwiftUI

@main
@MainActor
struct WorkflowsBrowserApp: App {
    @NSApplicationDelegateAdaptor(WorkflowsAppDelegate.self) private var delegate
    @StateObject private var store = BrowserStore()
    @StateObject private var updater = BrowserUpdater()

    var body: some Scene {
        Window("Workflow Browser", id: "main") {
            BrowserRootView(store: store, updater: updater)
                .frame(minWidth: 860, minHeight: 560)
                .background(WindowCloseBridge(store: store).frame(width: 0, height: 0))
                .onAppear {
                    delegate.store = store
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                    updater.startIfConfigured { [weak store = store] in
                        store?.flushPersistence()
                    }
                }
        }
        .defaultSize(width: 1320, height: 850)
        .commands { BrowserCommands(store: store, updater: updater) }
    }
}

@MainActor
final class WorkflowsAppDelegate: NSObject, NSApplicationDelegate {
    weak var store: BrowserStore?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let store else { return .terminateNow }
        guard store.confirmTermination() else { return .terminateCancel }
        store.flushPersistence()
        return .terminateNow
    }
}
#else
import Foundation
@main
enum WorkflowsBrowserUnsupportedPlatform {
    static func main() {
        print("Workflow Browser es una aplicación nativa de macOS 14 o posterior.")
    }
}
#endif
