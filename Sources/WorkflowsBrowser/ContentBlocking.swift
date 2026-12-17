#if os(macOS)
import Foundation
import WebKit
import WorkflowsCore

@MainActor
final class ContentBlocking {
    private(set) var ruleList: WKContentRuleList?
    private(set) var status = "Preparando reglas"

    func prepare(completion: @escaping (String?) -> Void) {
        guard let url = AppResources.bundle.url(forResource: "StarterBlockRules", withExtension: "json"),
              let json = try? String(contentsOf: url, encoding: .utf8),
              let store = WKContentRuleListStore.default() else {
            status = "Reglas no disponibles"
            completion("No se pudo cargar la lista inicial de bloqueo.")
            return
        }
        store.compileContentRuleList(
            forIdentifier: "workflows.starter.v1",
            encodedContentRuleList: json
        ) { [weak self] list, error in
            Task { @MainActor in
                if let list, error == nil {
                    self?.ruleList = list
                    self?.status = "Lista inicial preparada"
                    completion(nil)
                } else {
                    self?.ruleList = nil
                    self?.status = "Bloqueo no disponible. " + Self.failureDetails(error)
                    completion("No se pudo activar el bloqueo. El detalle está en Ajustes → Datos.")
                }
            }
        }
    }

    // Keep WebKit's domain/code and reason in the copyable diagnostics instead
    // of replacing every compiler error with the same generic message.
    private static func failureDetails(_ error: Error?) -> String {
        guard let error else { return "WebKit no devolvió una lista compilada ni un error." }
        let diagnostic = error as NSError
        return "\(diagnostic.domain) (\(diagnostic.code)): \(diagnostic.localizedDescription)"
    }

    func apply(to view: WKWebView, topLevelURL: URL?, settings: BrowserSettings) {
        // This prototype owns its content rule lists; extensions are not hosted.
        let controller = view.configuration.userContentController
        controller.removeAllContentRuleLists()
        guard settings.blockingEnabled, let ruleList else { return }
        if let host = topLevelURL?.host?.lowercased(),
           settings.allowedHosts.contains(where: { $0.lowercased() == host }) { return }
        controller.add(ruleList)
    }
}
#endif
