#if os(macOS)
import AppKit
import Foundation
import WebKit
import WorkflowsCore

@MainActor
final class WebSession: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let id: UUID
    let profileID: UUID
    let webView: WKWebView
    weak var owner: BrowserStore?
    var lastUsedAt = Date()
    var parentTabID: UUID?
    var childTabIDs = Set<UUID>()
    private(set) var hasEditedForm = false
    private(set) var hasPlayingMedia = false
    private(set) var info: TabRuntimeInfo
    private var observations: [NSKeyValueObservation] = []
    private var activityHandler: WeakActivityHandler?
    private var destroyed = false
    private var navigationID = UUID()
    private var googleSearchDarkEnabled: Bool?
    private var lastAppearanceURL: String?

    var isCapturing: Bool {
        webView.cameraCaptureState != .none || webView.microphoneCaptureState != .none
    }

    var hasOngoingActivity: Bool {
        hasEditedForm || hasPlayingMedia || isCapturing || !childTabIDs.isEmpty
    }

    var hasOpenerRelationship: Bool {
        parentTabID != nil || !childTabIDs.isEmpty
    }

    /// One predicate for automatic retention and confirmed manual release.
    var hasRetentionActivity: Bool {
        hasOngoingActivity || webView.isLoading || parentTabID != nil
    }

    init(
        id: UUID,
        profileID: UUID,
        configuration: WKWebViewConfiguration,
        owner: BrowserStore
    ) {
        self.id = id
        self.profileID = profileID
        self.owner = owner
        info = TabRuntimeInfo(id: id)
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        let handler = WeakActivityHandler(target: self)
        activityHandler = handler
        configuration.userContentController.add(handler, name: "workflowsActivity")
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.activityScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() },
            webView.observe(\.title, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() },
            webView.observe(\.url, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() },
            webView.observe(\.isLoading, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in self?.scheduleRefresh() }
        ]
    }

    private nonisolated func scheduleRefresh() {
        Task { @MainActor [weak self] in self?.refresh() }
    }

    func refresh() {
        guard !destroyed else { return }
        let currentURL = webView.url?.absoluteString
        if currentURL != lastAppearanceURL {
            lastAppearanceURL = currentURL
            applySearchAppearance()
        }
        info.title = webView.title ?? ""
        info.url = webView.url?.absoluteString
        info.progress = webView.estimatedProgress
        info.isLoading = webView.isLoading
        info.canGoBack = webView.canGoBack
        info.canGoForward = webView.canGoForward
        info.isBusy = hasRetentionActivity
        owner?.sessionDidUpdate(self)
    }

    func load(_ url: URL) {
        guard !destroyed else { return }
        info.error = nil
        owner?.applyBlocking(to: self, url: url)
        webView.load(URLRequest(url: url))
    }

    func setPhase(_ phase: TabPhase) { info.phase = phase }

    func setError(_ message: String) {
        info.error = message
        refresh()
    }

    func configure(keepAlive: Bool, inspectable: Bool, googleSearchDarkEnabled: Bool) {
        webView.configuration.preferences.inactiveSchedulingPolicy = keepAlive
            ? WKPreferences.InactiveSchedulingPolicy.none
            : WKPreferences.InactiveSchedulingPolicy.suspend
        webView.isInspectable = inspectable
        if self.googleSearchDarkEnabled != googleSearchDarkEnabled {
            self.googleSearchDarkEnabled = googleSearchDarkEnabled
            let installed = GoogleSearchAppearance.install(
                in: webView.configuration.userContentController,
                enabled: googleSearchDarkEnabled
            )
            if !installed {
                owner?.banner = "No se pudo cargar el tema de Google. Revisá la instalación de la app."
            }
            applySearchAppearance()
        }
    }

    private func applySearchAppearance() {
        guard !destroyed, let googleSearchDarkEnabled else { return }
        GoogleSearchAppearance.applyToCurrentDocument(in: webView, enabled: googleSearchDarkEnabled)
    }

    func destroy() {
        guard !destroyed else { return }
        destroyed = true
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        webView.stopLoading()
        webView.removeFromSuperview()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "workflowsActivity")
        owner = nil
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "workflowsActivity", message.frameInfo.isMainFrame,
              let flags = message.body as? [String: Any] else { return }
        // Only booleans cross this boundary. No form contents, passwords, URLs,
        // file operations or script-to-native commands are exposed.
        if (flags["dirty"] as? Bool) == true { hasEditedForm = true }
        hasPlayingMedia = flags["media"] as? Bool ?? hasPlayingMedia
        refresh()
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        navigationID = UUID()
        info.error = nil
        refresh()
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        hasEditedForm = false
        hasPlayingMedia = false
        applySearchAppearance()
        refresh()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        applySearchAppearance()
        refresh()
        releaseDetachedOpenerRelationship()
        owner?.scheduleResourceTrim()
    }

    private func releaseDetachedOpenerRelationship() {
        guard !destroyed, parentTabID != nil else { return }
        let finishedNavigationID = navigationID
        webView.evaluateJavaScript("window.opener !== null") { [weak self] result, error in
            // Unknown/error/true keeps the provisional protection. Only an
            // explicit false proves that this document has no live opener.
            guard error == nil, let hasOpener = result as? Bool, !hasOpener else { return }
            Task { @MainActor [weak self] in
                guard let self, !self.destroyed,
                      self.navigationID == finishedNavigationID,
                      !self.webView.isLoading else { return }
                self.owner?.sessionHasNoOpener(self)
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        reportNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reportNavigationError(error)
    }

    private func reportNavigationError(_ error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { refresh(); return }
        info.error = "No se pudo abrir la página. Revisá la conexión o intentá recargar."
        refresh()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        hasPlayingMedia = false
        info.error = "La página se detuvo. Recargala para continuar; el workflow sigue guardado."
        refresh()
        // Deliberately do not auto-reload: avoids loops under memory pressure.
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
        let scheme = url.scheme?.lowercased() ?? ""
        let isWeb = scheme == "http" || scheme == "https" || scheme == "blob"
            || url.absoluteString == "about:blank" || url.absoluteString == "about:srcdoc"
        if !isWeb {
            decisionHandler(.cancel)
            // External app launches must come from an explicit link and a native confirmation.
            if navigationAction.navigationType == .linkActivated,
               ["mailto", "tel"].contains(scheme), webView.window != nil {
                let alert = NSAlert()
                alert.messageText = "Abrir enlace en otra aplicación"
                alert.informativeText = "La página solicita abrir un enlace de tipo \(scheme)."
                alert.addButton(withTitle: "Abrir")
                alert.addButton(withTitle: "Cancelar")
                if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(url) }
            }
            return
        }
        if navigationAction.targetFrame?.isMainFrame == true {
            owner?.applyBlocking(to: self, url: url)
        }
        if navigationAction.shouldPerformDownload { decisionHandler(.download) }
        else { decisionHandler(.allow) }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        owner?.downloads.begin(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        owner?.downloads.begin(download)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        owner?.makePopup(from: self, configuration: configuration)
    }

    func webViewDidClose(_ webView: WKWebView) {
        owner?.closePopup(id)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping () -> Void
    ) {
        guard let window = availableWindow else { completionHandler(); return }
        let alert = makeAlert(frame: frame, text: message)
        alert.addButton(withTitle: "Aceptar")
        alert.beginSheetModal(for: window) { _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard let window = availableWindow else { completionHandler(false); return }
        let alert = makeAlert(frame: frame, text: message)
        alert.addButton(withTitle: "Aceptar")
        alert.addButton(withTitle: "Cancelar")
        alert.beginSheetModal(for: window) { response in completionHandler(response == .alertFirstButtonReturn) }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (String?) -> Void
    ) {
        guard let window = availableWindow else { completionHandler(nil); return }
        let alert = makeAlert(frame: frame, text: prompt)
        let field = NSTextField(string: defaultText ?? "")
        field.frame = NSRect(x: 0, y: 0, width: 300, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Aceptar")
        alert.addButton(withTitle: "Cancelar")
        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertFirstButtonReturn ? field.stringValue : nil)
        }
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        guard let window = availableWindow else { completionHandler(nil); return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.beginSheetModal(for: window) { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        // WebKit presents the origin permission, followed by macOS permissions.
        decisionHandler(.prompt)
    }

    private var availableWindow: NSWindow? {
        guard let window = webView.window, window.attachedSheet == nil else { return nil }
        return window
    }

    private func makeAlert(frame: WKFrameInfo, text: String) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = frame.securityOrigin.host.isEmpty ? "Mensaje de la página" : frame.securityOrigin.host
        alert.informativeText = String(text.prefix(2400))
        return alert
    }

    private static let activityScript = #"""
    (() => {
      let dirty = false;
      const report = () => {
        const media = Array.from(document.querySelectorAll("video,audio"))
          .some(el => !el.paused && !el.ended);
        try { window.webkit.messageHandlers.workflowsActivity.postMessage({dirty, media}); } catch (_) {}
      };
      document.addEventListener("input", event => {
        const target = event.target;
        if (target && typeof target.matches === "function"
            && (target.matches("input,textarea,select") || target.isContentEditable)) {
          dirty = true;
          report();
        }
      }, true);
      for (const event of ["play", "pause", "ended", "pageshow"]) {
        document.addEventListener(event, report, true);
      }
      report();
    })();
    """#
}

@MainActor
private final class WeakActivityHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebSession?
    init(target: WebSession) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
#endif
