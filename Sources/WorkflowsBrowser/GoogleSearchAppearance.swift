#if os(macOS)
import Foundation
import WebKit

/// Local presentation only. The script checks the actual document URL before
/// applying styles; no cookies, navigation, credentials or network APIs change.
@MainActor
enum GoogleSearchAppearance {
    private static let marker = "// workflow-google-search-appearance-v1"
    private static let template = readResource("GoogleSearchAppearance", withExtension: "js")
    private static let encodedStyles: String? = {
        guard let styles = readResource("GoogleSearchDark", withExtension: "css"),
              let encoded = try? JSONEncoder().encode(styles) else { return nil }
        return String(data: encoded, encoding: .utf8)
    }()

    private static func readResource(_ name: String, withExtension suffix: String) -> String? {
        guard let url = AppResources.bundle.url(forResource: name, withExtension: suffix) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    @discardableResult
    static func install(in controller: WKUserContentController, enabled: Bool) -> Bool {
        guard let template, template.hasPrefix(marker), let encodedStyles else { return false }
        let source = template
            .replacingOccurrences(of: "__WORKFLOW_SEARCH_DARK_ENABLED__", with: enabled ? "true" : "false")
            .replacingOccurrences(of: "__WORKFLOW_SEARCH_DARK_CSS__", with: encodedStyles)
        let script = WKUserScript(
            source: source,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .defaultClient
        )
        // Keep the activity observer and any unrelated scripts. Replace only
        // this feature's script so future documents receive the new preference.
        let otherScripts = controller.userScripts.filter { !$0.source.hasPrefix(marker) }
        controller.removeAllUserScripts()
        otherScripts.forEach { controller.addUserScript($0) }
        controller.addUserScript(script)
        return true
    }

    static func applyToCurrentDocument(in webView: WKWebView, enabled: Bool) {
        // This function exists only in WebKit's isolated client world. An early
        // call before document-start injection is harmless; commit/finish retry.
        let value = enabled ? "true" : "false"
        let script = "globalThis.__workflowSetGoogleSearchDark?.(\(value));"
        webView.evaluateJavaScript(script, in: nil, in: .defaultClient, completionHandler: nil)
    }
}
#endif
