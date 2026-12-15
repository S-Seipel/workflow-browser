#if os(macOS)
import AppKit
import Foundation
import WebKit

enum TabPhase: String {
    case active, paused, saved, background
}

struct TabRuntimeInfo: Identifiable {
    let id: UUID
    var phase: TabPhase = .saved
    var title: String = ""
    var url: String?
    var progress: Double = 0
    var isLoading: Bool = false
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var error: String?
    var isBusy: Bool = false
}

enum AppResources {
    static var bundle: Bundle {
        // SwiftPM's generated accessor can depend on the build directory.
        // A packaged app resolves its bundled resources before that fallback.
        if let resources = Bundle.main.resourceURL {
            let url = resources.appendingPathComponent("WorkflowsBrowser_WorkflowsBrowser.bundle")
            if let bundle = Bundle(url: url) { return bundle }
        }
        return Bundle.module
    }
}
#endif
