#if os(macOS)
import AppKit
import Foundation
import WebKit

@MainActor
final class DownloadCoordinator: NSObject, WKDownloadDelegate {
    private struct Job {
        let download: WKDownload
        var temporaryURL: URL?
        var destinationURL: URL?
    }
    private var jobs: [ObjectIdentifier: Job] = [:]
    var onMessage: ((String) -> Void)?
    var activeCount: Int { jobs.count }

    func begin(_ download: WKDownload) {
        jobs[ObjectIdentifier(download)] = Job(download: download)
        download.delegate = self
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping (URL?) -> Void
    ) {
        let key = ObjectIdentifier(download)
        let panel = NSSavePanel()
        panel.title = "Guardar descarga"
        panel.nameFieldStringValue = URL(fileURLWithPath: suggestedFilename).lastPathComponent
        guard panel.runModal() == .OK, let destination = panel.url else {
            jobs.removeValue(forKey: key)
            completionHandler(nil)
            return
        }
        // Download beside the destination, then replace only after completion.
        // A failed transfer must not erase the user's existing file.
        let temporary = destination.deletingLastPathComponent()
            .appendingPathComponent(".workflows-download-\(UUID().uuidString)")
        jobs[key]?.destinationURL = destination
        jobs[key]?.temporaryURL = temporary
        completionHandler(temporary)
        onMessage?("Descarga iniciada.")
    }

    func downloadDidFinish(_ download: WKDownload) {
        let key = ObjectIdentifier(download)
        guard let job = jobs.removeValue(forKey: key),
              let temporary = job.temporaryURL, let destination = job.destinationURL else { return }
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: destination)
            }
            onMessage?("Descarga guardada: \(destination.lastPathComponent)")
        } catch {
            // Leave a completed temporary file available for recovery.
            onMessage?("La descarga terminó, pero no se pudo mover al destino. El archivo temporal sigue en esa carpeta.")
        }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        let job = jobs.removeValue(forKey: ObjectIdentifier(download))
        if let temporary = job?.temporaryURL { try? FileManager.default.removeItem(at: temporary) }
        onMessage?("La descarga no se completó. Podés volver a iniciarla desde la página.")
    }

    func cancelAll() {
        let current = Array(jobs.values)
        jobs.removeAll()
        for job in current {
            job.download.cancel { _ in }
            if let temporary = job.temporaryURL { try? FileManager.default.removeItem(at: temporary) }
        }
    }
}
#endif
