import Foundation
import XCTest
@testable import WorkflowsCore

final class SnapshotStoreTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_700_000_000.125)

    private func withTemporaryStore(_ body: (SnapshotStore, URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("WorkflowsCoreTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(SnapshotStore(directory: directory), directory)
    }

    func testAbsentDocumentAndAtomicRoundTripWithSharedExportFormat() throws {
        try withTemporaryStore { store, _ in
            XCTAssertNil(try store.load())
            let state = BrowserState.starter(at: date)
            try store.save(state)
            XCTAssertEqual(try store.load(), state)
            XCTAssertEqual(try SnapshotStore.decode(SnapshotStore.encode(state)), state)
            XCTAssertEqual(try Data(contentsOf: store.primaryURL), try SnapshotStore.encode(state))
        }
    }

    func testSecondSavePreservesPreviousValidatedSnapshot() throws {
        try withTemporaryStore { store, _ in
            let first = BrowserState.starter(at: date)
            try store.save(first)
            var next = first
            next.apply(.renameProfile(first.profiles[0].id, "Personal actualizado"), at: date)
            try store.save(next)
            XCTAssertEqual(try store.load(), next)
            XCTAssertEqual(try SnapshotStore.decode(Data(contentsOf: store.backupURL)), first)
        }
    }

    func testCorruptPrimaryCannotBeOverwrittenByFallbackState() throws {
        try withTemporaryStore { store, _ in
            let first = BrowserState.starter(at: date)
            try store.save(first)
            try store.save(first)
            let backup = try Data(contentsOf: store.backupURL)
            let corrupt = Data("{ incomplete document".utf8)
            try corrupt.write(to: store.primaryURL)
            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.save(BrowserState.starter(at: date)))
            XCTAssertEqual(try Data(contentsOf: store.primaryURL), corrupt)
            XCTAssertEqual(try Data(contentsOf: store.backupURL), backup)
        }
    }

    func testFutureSchemaIsRejectedBeforeDecodingOrReplacingItsContents() throws {
        try withTemporaryStore { store, directory in
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let future = Data("{\"schemaVersion\":999,\"newLayout\":true}".utf8)
            try future.write(to: store.primaryURL)
            XCTAssertThrowsError(try store.load()) { error in
                XCTAssertEqual(error as? BrowserStateValidationError, .unsupportedSchemaVersion(999))
            }
            XCTAssertThrowsError(try store.save(BrowserState.starter(at: date)))
            XCTAssertEqual(try Data(contentsOf: store.primaryURL), future)
            XCTAssertFalse(FileManager.default.fileExists(atPath: store.backupURL.path))
        }
    }

    func testExplicitRecoveryPreservesExactOriginalBytes() throws {
        try withTemporaryStore { store, directory in
            let state = BrowserState.starter(at: date)
            try store.save(state)
            try store.save(state)
            let corrupt = Data([0x00, 0xFF, 0x7B, 0x23])
            try corrupt.write(to: store.primaryURL)
            XCTAssertEqual(try store.restoreBackup(), state)
            XCTAssertEqual(try store.load(), state)
            let preserved = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent.hasPrefix("workspace.preserved-") }
            XCTAssertEqual(preserved.count, 1)
            XCTAssertEqual(try Data(contentsOf: XCTUnwrap(preserved.first)), corrupt)
        }
    }

    func testInvalidBackupDoesNotChangePrimaryDuringRecovery() throws {
        try withTemporaryStore { store, _ in
            let state = BrowserState.starter(at: date)
            try store.save(state)
            let primary = try Data(contentsOf: store.primaryURL)
            try Data("not json".utf8).write(to: store.backupURL)
            XCTAssertThrowsError(try store.restoreBackup())
            XCTAssertEqual(try Data(contentsOf: store.primaryURL), primary)
        }
    }

    func testMissingPrimaryWithBackupRequiresExplicitRecovery() throws {
        try withTemporaryStore { store, _ in
            let state = BrowserState.starter(at: date)
            try store.save(state)
            try store.save(state)
            try FileManager.default.removeItem(at: store.primaryURL)
            XCTAssertThrowsError(try store.load()) { error in
                XCTAssertEqual(error as? SnapshotStoreError, .primaryMissingWithBackup)
            }
            XCTAssertThrowsError(try store.save(BrowserState.starter(at: date)))
            XCTAssertEqual(try store.restoreBackup(), state)
            XCTAssertEqual(try store.load(), state)
        }
    }

    func testInvalidInMemoryStateCannotReplaceValidDocument() throws {
        try withTemporaryStore { store, _ in
            var state = BrowserState.starter(at: date)
            try store.save(state)
            let original = try Data(contentsOf: store.primaryURL)
            state.profiles[0].workflows[0].tabs[0].url = "https://user:password@example.test/"
            XCTAssertThrowsError(try store.save(state))
            XCTAssertEqual(try Data(contentsOf: store.primaryURL), original)
        }
    }

    func testImportValidationRejectsDuplicateIdentifiers() throws {
        var state = BrowserState.starter(at: date)
        let duplicateID = state.profiles[0].id
        state.profiles[1].id = duplicateID
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        let invalid = try encoder.encode(state)
        XCTAssertThrowsError(try SnapshotStore.decode(invalid)) { error in
            XCTAssertEqual(error as? BrowserStateValidationError, .duplicateIdentifier(duplicateID))
        }
    }
}
