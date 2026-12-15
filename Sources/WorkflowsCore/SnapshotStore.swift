import Foundation

public enum SnapshotStoreError: Error, Equatable, LocalizedError, Sendable {
    case invalidDocument
    case primaryMissingWithBackup
    case missingBackup

    public var errorDescription: String? {
        switch self {
        case .invalidDocument:
            return "El documento no se pudo leer como una sesión de Workflow Browser. Se conservó el archivo."
        case .primaryMissingWithBackup:
            return "Falta el documento principal, pero existe un respaldo. Restauralo antes de guardar una sesión nueva."
        case .missingBackup:
            return "No hay un respaldo disponible para restaurar."
        }
    }
}

/// A single process should use one store instance for a document directory.
/// The lock serializes this instance's operations; it is not an interprocess
/// transaction lock. JSON stores organization, not browser credentials.
public final class SnapshotStore: @unchecked Sendable {
    public let primaryURL: URL
    public let backupURL: URL

    private let directory: URL
    private let lock = NSLock()
    private let fileManager: FileManager

    public init(directory: URL) {
        self.directory = directory
        self.primaryURL = directory.appendingPathComponent("workspace.json", isDirectory: false)
        self.backupURL = directory.appendingPathComponent("workspace.backup.json", isDirectory: false)
        self.fileManager = FileManager()
    }

    /// nil means there is no primary document and no recoverable backup.
    /// Corruption and future versions are surfaced, never silently reset.
    public func load() throws -> BrowserState? {
        lock.lock()
        defer { lock.unlock() }
        guard fileManager.fileExists(atPath: primaryURL.path) else {
            if fileManager.fileExists(atPath: backupURL.path) {
                throw SnapshotStoreError.primaryMissingWithBackup
            }
            return nil
        }
        return try Self.decode(Data(contentsOf: primaryURL))
    }

    /// Retains the previous validated primary as the backup. Both replacements
    /// use atomic writes. A failed primary write leaves the previous document
    /// in place; no fallback starter state may overwrite an unreadable primary.
    public func save(_ state: BrowserState) throws {
        lock.lock()
        defer { lock.unlock() }

        let encoded = try Self.encode(state)
        let previous: Data?
        if fileManager.fileExists(atPath: primaryURL.path) {
            let existing = try Data(contentsOf: primaryURL)
            _ = try Self.decode(existing)
            previous = existing
        } else {
            guard !fileManager.fileExists(atPath: backupURL.path) else {
                throw SnapshotStoreError.primaryMissingWithBackup
            }
            previous = nil
        }

        try prepareDirectory()
        if let previous { try atomicWrite(previous, to: backupURL) }
        try atomicWrite(encoded, to: primaryURL)
    }

    /// Explicit recovery is the only operation allowed to replace an invalid
    /// primary. Its exact original bytes are preserved in a separate file.
    /// Backup validation and preservation both complete before replacement.
    public func restoreBackup() throws -> BrowserState {
        lock.lock()
        defer { lock.unlock() }

        guard fileManager.fileExists(atPath: backupURL.path) else {
            throw SnapshotStoreError.missingBackup
        }
        let backup = try Data(contentsOf: backupURL)
        let restored = try Self.decode(backup)
        try prepareDirectory()
        if fileManager.fileExists(atPath: primaryURL.path) {
            let original = try Data(contentsOf: primaryURL)
            let preserved = directory.appendingPathComponent("workspace.preserved-\(UUID().uuidString).json")
            try original.write(to: preserved, options: .withoutOverwriting)
            try makePrivate(preserved)
        }
        try atomicWrite(backup, to: primaryURL)
        return restored
    }

    /// The export format is the same versioned format used for local sessions.
    public static func encode(_ state: BrowserState) throws -> Data {
        try state.validate()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(state)
    }

    public static func decode(_ data: Data) throws -> BrowserState {
        struct Header: Decodable { let schemaVersion: Int }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970

        let header: Header
        do {
            header = try decoder.decode(Header.self, from: data)
        } catch {
            // Avoid carrying malformed document contents into UI diagnostics.
            throw SnapshotStoreError.invalidDocument
        }
        guard header.schemaVersion == BrowserState.currentSchemaVersion else {
            throw BrowserStateValidationError.unsupportedSchemaVersion(header.schemaVersion)
        }
        let state: BrowserState
        do {
            state = try decoder.decode(BrowserState.self, from: data)
        } catch {
            throw SnapshotStoreError.invalidDocument
        }
        try state.validate()
        return state
    }

    private func prepareDirectory() throws {
        try fileManager.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
    }

    private func atomicWrite(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: .atomic)
        try makePrivate(url)
    }

    private func makePrivate(_ url: URL) throws {
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
