#!/usr/bin/env swift
// Compile the actual bundled JSON with WebKit. A generic JSON/regex parser
// accepts constructs that WKContentRuleListStore rejects (including `|`).
import Foundation
import WebKit

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("Error: " + message + "\n").utf8))
    exit(1)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 1 else {
    stop("Uso: verify-content-rules.swift <StarterBlockRules.json>")
}

let source = URL(fileURLWithPath: arguments[0])
let sourceJSON: String
do {
    sourceJSON = try String(contentsOf: source, encoding: .utf8)
    guard let data = sourceJSON.data(using: .utf8),
          let rules = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
          !rules.isEmpty else {
        stop("La lista de bloqueo debe ser un array JSON no vacío de reglas.")
    }
} catch {
    stop("No se pudo leer la lista de bloqueo: \(error.localizedDescription)")
}

let temporaryDirectory = FileManager.default.temporaryDirectory
    .appendingPathComponent("workflow-rule-validation-" + UUID().uuidString, isDirectory: true)
do {
    try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: false)
} catch {
    stop("No se pudo crear el almacén temporal de reglas: \(error.localizedDescription)")
}

func cleanup() {
    try? FileManager.default.removeItem(at: temporaryDirectory)
}

// WebKit completes work on its main run loop. Pump that loop instead of
// blocking it on a semaphore; bound the check even if a callback never arrives.
let timeout = Timer.scheduledTimer(withTimeInterval: 20, repeats: false) { _ in
    cleanup()
    stop("WebKit no terminó de compilar las reglas en 20 segundos.")
}

Task { @MainActor in
    do {
        guard let store = WKContentRuleListStore(url: temporaryDirectory) else {
            cleanup()
            stop("WebKit no pudo crear el almacén temporal de reglas.")
        }
        let identifier = "workflows.validation." + UUID().uuidString
        guard let compiled = try await store.compileContentRuleList(
            forIdentifier: identifier,
            encodedContentRuleList: sourceJSON
        ), compiled.identifier == identifier else {
            cleanup()
            stop("WebKit no devolvió la lista compilada esperada.")
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            store.removeContentRuleList(forIdentifier: identifier) { error in
                if let error { continuation.resume(throwing: error) }
                else { continuation.resume(returning: ()) }
            }
        }
        timeout.invalidate()
        cleanup()
        print("Reglas de bloqueo compiladas y verificadas por WebKit.")
        exit(0)
    } catch {
        timeout.invalidate()
        cleanup()
        let error = error as NSError
        stop("WebKit rechazó la lista: \(error.domain) (\(error.code)): \(error.localizedDescription)")
    }
}

RunLoop.main.run()
cleanup()
stop("El run loop terminó sin completar la validación de WebKit.")
