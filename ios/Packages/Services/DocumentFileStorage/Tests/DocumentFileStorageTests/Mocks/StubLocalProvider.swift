import AutomergeStoreApi
import Foundation
import StorageApi

final class StubLocalProvider: SpaceFileProvider {
    let localFileURL = URL(fileURLWithPath: "/local/keep.keep")
    var linkedFileURL: URL? { nil }
    var hasLink: Bool { false }

    func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        (StubFile(url: localFileURL), false)
    }

    func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        StubFile(url: url)
    }

    func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        StubFile(url: folderURL)
    }

    func linkFile(at url: URL) throws -> SpaceFile { StubFile(url: url) }
    func link(_ url: URL) throws {}
    func unlink() {}

    func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        StubFile(url: localFileURL)
    }

    func localFileContents() -> Data? { nil }
    func restoreLocalFile(_ contents: Data?) {}
    func writeTemporaryCopy(_ contents: Data) throws -> URL { localFileURL }

    func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        localFileURL
    }

    func openError(from error: Error) -> DocumentOpenError {
        .readFailed(description: "local")
    }
}

final class StubFile: SpaceFile {
    let url: URL
    weak var delegate: SpaceFileDelegate?

    init(url: URL) {
        self.url = url
    }

    func open() async throws -> SpaceFileVersion? { nil }
    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult { .written(nil) }
    func setNeedsWrite() {}
    func conflictCopies() throws -> [SpaceFileConflictCopy] { [] }
    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {}
    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck { .unchanged }
    func close() async {}
    func closeDiscardingChanges() async {}
}
