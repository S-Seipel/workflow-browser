#if os(macOS)
import AppKit
import SwiftUI
import WebKit

/// Only the selected view belongs to the window. Removing a view here is
/// essential: opacity/hidden tabs do not establish WebKit's inactive policy.
struct WebViewHost: NSViewRepresentable {
    let webView: WKWebView?

    func makeNSView(context: Context) -> NSView {
        let host = NSView()
        host.wantsLayer = true
        return host
    }

    func updateNSView(_ host: NSView, context: Context) {
        if let webView, host.subviews.first === webView { return }
        host.subviews.forEach { $0.removeFromSuperview() }
        guard let webView else { return }
        webView.removeFromSuperview()
        webView.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            webView.topAnchor.constraint(equalTo: host.topAnchor),
            webView.bottomAnchor.constraint(equalTo: host.bottomAnchor)
        ])
    }

    static func dismantleNSView(_ host: NSView, coordinator: Void) {
        host.subviews.forEach { $0.removeFromSuperview() }
    }
}
#endif
