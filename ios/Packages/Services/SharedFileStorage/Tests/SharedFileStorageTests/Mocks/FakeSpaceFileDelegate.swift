import AutomergeStoreApi
import Foundation
import StorageApi

/// A store whose document is plain bytes. Bytes that begin with "?" can't be read, nor can an empty file.
final class FakeSpaceFileDelegate: SpaceFileDelegate {
    var contents = Data()
    var opened: Data?
    var received: [Data] = []
    var needsWriteCount = 0
    var shouldCompact = false
    /// Called when bytes turn out to be unreadable, before that is reported.
    var onUnreadable: (() -> Void)?

    func spaceFileDidOpen(with contents: Data) throws {
        try check(contents)
        opened = contents
        self.contents = contents
    }

    func spaceFileDidReceiveRemoteContents(_ contents: Data) throws {
        try check(contents)
        received.append(contents)
    }

    func spaceFileDidDetectConflictCopies() {}

    func spaceFileNeedsWrite() {
        needsWriteCount += 1
    }

    func spaceFileContentsForWrite() throws -> Data {
        contents
    }

    func spaceFileShouldCompactBeforeSuspending() -> Bool {
        shouldCompact
    }
}

// MARK: - Private Methods

private extension FakeSpaceFileDelegate {
    /// A complete document ends with ".", so the start of one is unreadable.
    func check(_ contents: Data) throws {
        guard contents.last == UInt8(ascii: "."), contents.first != UInt8(ascii: "?") else {
            onUnreadable?()
            throw DocumentOpenError.unreadable(description: "test")
        }
    }
}
