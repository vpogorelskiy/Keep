import AutomergeStoreApi
import Foundation
import StorageApi

/// Stands in for the store: records the bytes a file hands over and supplies the bytes to write.
final class FakeSpaceFileDelegate: SpaceFileDelegate, @unchecked Sendable {
    // MARK: - Public Variables

    var openedContents: Data? {
        lock.withLock { opened }
    }

    var remoteContents: [Data] {
        lock.withLock { remote }
    }

    /// Thrown from `spaceFileDidOpen(with:)`.
    var openError: Error?
    var contentsToWrite = Data("written".utf8)
    private(set) var conflictNotifications = 0

    // MARK: - Public Methods

    func spaceFileDidOpen(with contents: Data) throws {
        if let openError {
            throw openError
        }
        lock.withLock { opened = contents }
    }

    func spaceFileDidReceiveRemoteContents(_ contents: Data) throws {
        lock.withLock { remote.append(contents) }
    }

    func spaceFileDidDetectConflictCopies() {
        conflictNotifications += 1
    }

    func spaceFileNeedsWrite() {}

    func spaceFileContentsForWrite() throws -> Data {
        contentsToWrite
    }

    func spaceFileShouldCompactBeforeSuspending() -> Bool {
        false
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var opened: Data?
    private var remote: [Data] = []
}
