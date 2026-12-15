#if os(macOS)
import AppKit
import Combine
import CryptoKit
import Foundation
import Sparkle

/// Owns Sparkle's public updater for the lifetime of the application.
///
/// Unconfigured development builds do not construct or start an updater. The
/// signed bundle supplies the trust root and HTTPS feed; neither is editable
/// from a web page, imported workspace, environment variable, or user defaults.
@MainActor
final class BrowserUpdater: NSObject, ObservableObject, SPUUpdaterDelegate {
    @Published private(set) var isConfigured = false
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var automaticallyChecksForUpdates = false
    @Published private(set) var automaticallyDownloadsUpdates = false
    @Published private(set) var allowsAutomaticUpdates = false
    @Published private(set) var lastCheckDate: Date?
    @Published private(set) var statusMessage = "Las actualizaciones todavía no se iniciaron."

    private var controller: SPUStandardUpdaterController?
    private var configuration: BrowserUpdateConfiguration?
    private var attemptedStart = false
    private var foundUpdate = false
    private var prepareForRelaunch: (() -> Void)?

    var feedURL: URL? { configuration?.feedURL }

    var versionSummary: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        guard let version, !version.isEmpty else { return "Versión de desarrollo" }
        guard let build, !build.isEmpty else { return version }
        return "\(version) (\(build))"
    }

    /// Call after the main application window is loaded, not while creating a
    /// preview or a command-line SwiftPM executable.
    func startIfConfigured(prepareForRelaunch: (() -> Void)? = nil) {
        if let prepareForRelaunch { self.prepareForRelaunch = prepareForRelaunch }
        guard !attemptedStart else { return }
        attemptedStart = true

        do {
            configuration = try BrowserUpdateConfiguration.load(from: .main)
            let candidate = SPUStandardUpdaterController(
                startingUpdater: false,
                updaterDelegate: self,
                userDriverDelegate: nil
            )

            // The standard controller's startUpdater() displays a delayed
            // configuration alert. SPUUpdater.start() exposes the same startup
            // validation as a throwing API, so a bad build fails closed quietly.
            try candidate.updater.start()
            controller = candidate
            isConfigured = true
            statusMessage = "Canal de actualizaciones configurado."
            lastCheckDate = candidate.updater.lastUpdateCheckDate
            observe(candidate.updater)
        } catch {
            controller = nil
            configuration = nil
            isConfigured = false
            canCheckForUpdates = false
            statusMessage = error.localizedDescription
        }
    }

    func checkForUpdates() {
        guard isConfigured, let updater = controller?.updater,
              updater.canCheckForUpdates else { return }
        updater.checkForUpdates()
    }

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        guard isConfigured, let updater = controller?.updater else { return }
        // Sparkle persists the user's preference. Initial defaults belong in
        // Info.plist and are never forced again on subsequent launches.
        updater.automaticallyChecksForUpdates = enabled
    }

    func setAutomaticallyDownloadsUpdates(_ enabled: Bool) {
        guard isConfigured, let updater = controller?.updater,
              updater.allowsAutomaticUpdates else { return }
        updater.automaticallyDownloadsUpdates = enabled
    }

    private func observe(_ updater: SPUUpdater) {
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$canCheckForUpdates)
        updater.publisher(for: \.automaticallyChecksForUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$automaticallyChecksForUpdates)
        updater.publisher(for: \.automaticallyDownloadsUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$automaticallyDownloadsUpdates)
        updater.publisher(for: \.allowsAutomaticUpdates)
            .receive(on: DispatchQueue.main)
            .assign(to: &$allowsAutomaticUpdates)
    }

    // Pin the validated bundle feed rather than inheriting an obsolete feed
    // override in Sparkle's preference domain.
    func feedURLString(for updater: SPUUpdater) -> String? {
        configuration?.feedURL.absoluteString
    }

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard let configuration, updater.feedURL == configuration.feedURL else {
            throw BrowserUpdateConfiguration.Failure.invalidFeed
        }
        foundUpdate = false
        statusMessage = "Buscando actualizaciones…"
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        foundUpdate = true
        statusMessage = "Hay una actualización disponible."
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        foundUpdate = false
        statusMessage = "No hay una actualización compatible disponible."
        lastCheckDate = updater.lastUpdateCheckDate
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        lastCheckDate = updater.lastUpdateCheckDate
        if let error {
            // Includes Sparkle's localized no-update/cancellation descriptions.
            // Network failures are status text here, not an additional alert.
            statusMessage = error.localizedDescription
        } else if !foundUpdate {
            statusMessage = "La búsqueda de actualizaciones terminó."
        }
    }

    func updaterWillRelaunchApplication(_ updater: SPUUpdater) {
        // Preserve organization before a relaunch. Sparkle uses normal app
        // termination; the existing window/app delegates retain their checks
        // for unsaved forms, downloads and persistence failures.
        prepareForRelaunch?()
    }
}

private struct BrowserUpdateConfiguration {
    let feedURL: URL

    enum Failure: LocalizedError {
        case notPackaged
        case missingIdentity
        case invalidFeed
        case invalidPublicKey
        case missingSignaturePolicy
        case missingAutomaticCheckDefault

        var errorDescription: String? {
            switch self {
            case .notPackaged:
                return "Las actualizaciones están disponibles en la app empaquetada, no en el ejecutable de desarrollo."
            case .missingIdentity:
                return "Esta compilación no tiene una identidad y versión válidas para actualizarse."
            case .invalidFeed:
                return "Esta compilación no tiene un canal HTTPS de actualizaciones válido."
            case .invalidPublicKey:
                return "Las actualizaciones están desactivadas: esta compilación no incluye una clave pública de firma válida."
            case .missingSignaturePolicy:
                return "Las actualizaciones están desactivadas: esta compilación no exige todas las verificaciones del canal firmado."
            case .missingAutomaticCheckDefault:
                return "Las actualizaciones están desactivadas: falta definir la preferencia inicial de búsqueda en esta compilación."
            }
        }
    }

    static func load(from bundle: Bundle) throws -> BrowserUpdateConfiguration {
        guard bundle.bundleURL.pathExtension.lowercased() == "app" else {
            throw Failure.notPackaged
        }
        guard let identity = bundle.bundleIdentifier, !identity.isEmpty,
              let version = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
              !version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Failure.missingIdentity
        }

        guard let rawFeed = bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              let components = URLComponents(string: rawFeed.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.fragment == nil,
              let feedURL = components.url else {
            throw Failure.invalidFeed
        }

        guard let rawKey = bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              let key = Data(base64Encoded: rawKey.trimmingCharacters(in: .whitespacesAndNewlines)),
              key.count == 32, key.contains(where: { $0 != 0 }),
              (try? Curve25519.Signing.PublicKey(rawRepresentation: key)) != nil else {
            throw Failure.invalidPublicKey
        }

        // Cryptographic verification is performed by Sparkle. These guards
        // prevent accidentally shipping a build that weakens the signed channel.
        for flag in [
            "SUVerifyUpdateBeforeExtraction",
            "SURequireSignedFeed",
            "SURequireFeedBundleIdentifier"
        ] {
            guard (bundle.object(forInfoDictionaryKey: flag) as? Bool) == true else {
                throw Failure.missingSignaturePolicy
            }
        }
        // Presence (true or false) suppresses Sparkle's permission prompt.
        // The actual user choice and automatic-download default remain Sparkle's.
        guard bundle.object(forInfoDictionaryKey: "SUEnableAutomaticChecks") is Bool else {
            throw Failure.missingAutomaticCheckDefault
        }
        return BrowserUpdateConfiguration(feedURL: feedURL)
    }
}
#endif
