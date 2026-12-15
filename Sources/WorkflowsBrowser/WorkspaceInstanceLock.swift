#if os(macOS)
import Darwin
import Foundation

/// The JSON store is atomic, but two independent app processes must not both
/// mutate the same workspace. This lock is released automatically on exit.
final class WorkspaceInstanceLock {
    private let descriptor: Int32

    init(directory: URL) throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let path = directory.appendingPathComponent(".instance.lock").path
        let fd = Darwin.open(path, O_CREAT | O_RDWR, mode_t(0o600))
        guard fd >= 0 else { throw LockError.unavailable }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            Darwin.close(fd)
            throw LockError.unavailable
        }
        descriptor = fd
    }

    deinit {
        flock(descriptor, LOCK_UN)
        Darwin.close(descriptor)
    }

    private enum LockError: Error { case unavailable }
}
#endif
