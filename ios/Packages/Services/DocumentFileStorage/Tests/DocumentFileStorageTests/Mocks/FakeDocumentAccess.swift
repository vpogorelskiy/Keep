import DocumentFileStorage
import Foundation

/// Documents in memory, with the failures another app's storage can have.
final class FakeDocumentAccess: DocumentAccess, @unchecked Sendable {
    // MARK: - Public Variables

    /// Fails every call that reaches a document.
    var failure: DocumentAccessError?
    var writeFailure: DocumentAccessError?
    /// How many bytes a failing write still puts into the document; nil leaves it as it was.
    var bytesOfAFailingWrite: Int?
    var isWritable = true
    /// How long a read takes.
    var readDelay: Duration?
    /// Called after a read took its bytes, before it returns them.
    var onRead: (() -> Void)?
    /// Holds a read back after ``onRead`` until the gate opens.
    var readGate: AsyncGate?
    private(set) var readCount = 0
    private(set) var writeCount = 0
    private(set) var persisted: Set<URL> = []

    // MARK: - Public Methods

    func contents(of url: URL) -> Data? {
        documents[url]?.contents
    }

    /// Another app writes the document.
    func put(
        _ contents: Data,
        at url: URL,
        modificationDate: Date? = nil
    ) {
        clock += 1
        let date = modificationDate ?? Date(timeIntervalSince1970: clock)
        documents[url] = Document(contents: contents, modificationDate: date)
    }

    func delete(_ url: URL) {
        documents[url] = nil
    }

    func revokeAccess(to url: URL) {
        persisted.remove(url)
    }

    func metadata(of url: URL) async throws -> DocumentMetadata {
        let document = try document(at: url)
        return DocumentMetadata(
            name: url.lastPathComponent,
            modificationDate: document.modificationDate,
            size: document.contents.count,
            isWritable: isWritable
        )
    }

    func read(_ url: URL) async throws -> Data {
        if let readDelay {
            // The delay itself is what the test needs.
            // swiftlint:disable:next test_fixed_sleep
            try await Task.sleep(for: readDelay)
        }
        let contents = try document(at: url).contents
        readCount += 1
        onRead?()
        await readGate?.wait()
        return contents
    }

    func write(
        _ contents: Data,
        to url: URL
    ) async throws {
        _ = try document(at: url)
        if let writeFailure {
            if let bytesOfAFailingWrite {
                put(contents.prefix(bytesOfAFailingWrite), at: url)
            }
            throw writeFailure
        }
        writeCount += 1
        put(contents, at: url)
    }

    func hasPersistedAccess(to url: URL) -> Bool {
        persisted.contains(url)
    }

    func persistAccess(to url: URL) throws {
        if failure == .accessDenied {
            throw DocumentAccessError.accessDenied
        }
        persisted.insert(url)
    }

    func releaseAccess(to url: URL) {
        persisted.remove(url)
    }

    // MARK: - Private Variables

    fileprivate struct Document {
        let contents: Data
        let modificationDate: Date
    }

    private var documents: [URL: Document] = [:]
    /// Long ago, so that a modification date counts as settled.
    private var clock: TimeInterval = 1_000
}

// MARK: - Private Methods

private extension FakeDocumentAccess {
    func document(at url: URL) throws -> Document {
        if let failure { throw failure }
        guard let document = documents[url] else { throw DocumentAccessError.notFound }
        return document
    }
}

// MARK: - AsyncGate

/// Lets everyone through once it is open.
actor AsyncGate {
    // MARK: - Public Methods

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters = []
    }

    // MARK: - Private Variables

    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
}
