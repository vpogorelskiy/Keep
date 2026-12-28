import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// One opened space file of `LocalSpaceFileProvider`.
///
/// No other device writes it, so it has no versions and no conflict copies. Writes replace the file
/// atomically: a failed one leaves it as it was.
final class LocalSpaceFile: @unchecked Sendable {
    // MARK: - Public Variables

    let url: URL
    weak var delegate: SpaceFileDelegate?

    // MARK: - Constructors

    init(url: URL) {
        self.url = url
    }

    // MARK: - Public Methods

    /// Writes when the delegate has appended changes to fold into a compact file. A failure is logged:
    /// the file still holds every change.
    func compactIfNeeded() {
        guard delegate?.spaceFileShouldCompactBeforeSuspending() == true else { return }
        do {
            try writeNow()
        } catch {
            Logger.shared.error("[LocalSpaceFile] compacting failed: \(error)")
        }
    }

    // MARK: - Private Variables

    private let lock = NSLock()
}

// MARK: - SpaceFile

extension LocalSpaceFile: SpaceFile {
    func open() async throws -> SpaceFileVersion? {
        try Task.checkCancellation()
        guard FileManager.default.fileExists(atPath: url.path) else { throw DocumentOpenError.missing }
        try delegate?.spaceFileDidOpen(with: Data(contentsOf: url))
        return nil
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        try writeNow()
        return .written(nil)
    }

    /// Writes at once: nothing autosaves a local file later.
    func setNeedsWrite() {
        do {
            try writeNow()
        } catch {
            Logger.shared.error("[LocalSpaceFile] writing a merged document failed: \(error)")
        }
    }

    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        []
    }

    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {}

    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        FileManager.default.fileExists(atPath: url.path) ? .unchanged : .lost(.missing)
    }

    // Every change is written as it is made, so closing has nothing left to write.
    func close() async {}

    func closeDiscardingChanges() async {}
}

// MARK: - Private Methods

private extension LocalSpaceFile {
    func writeNow() throws {
        try lock.withLock {
            guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
            try delegate.spaceFileContentsForWrite().write(to: url, options: .atomic)
        }
    }
}
