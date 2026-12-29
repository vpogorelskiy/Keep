import CoreUtilities
import DocumentFileStorage
import Foundation

/// The documents of other apps through Android's Storage Access Framework (ADR 0086).
final class AndroidDocumentAccess: DocumentAccess, @unchecked Sendable {
    // MARK: - Public Methods

    func metadata(of url: URL) async throws -> DocumentMetadata {
        let address = url.absoluteString
        let result = try await limited { $0.metadata(address) }
        return DocumentMetadata(
            name: result.name,
            modificationDate: result.modified > 0 ? Date(timeIntervalSince1970: Double(result.modified) / 1000) : nil,
            size: result.size >= 0 ? Int(result.size) : nil,
            isWritable: result.isWritable
        )
    }

    func read(_ url: URL) async throws -> Data {
        let address = url.absoluteString
        guard let contents = try await limited({ $0.read(address) }).contents else {
            throw DocumentAccessError.unavailable(description: "The document was read without contents")
        }
        return contents
    }

    /// Runs to its end: a write given up halfway could mix with the next one.
    func write(
        _ contents: Data,
        to url: URL
    ) async throws {
        let address = url.absoluteString
        let resolver = resolver
        let result = await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: resolver.write(address, contents: contents)) }
        }
        try check(result)
    }

    func hasPersistedAccess(to url: URL) -> Bool {
        resolver.hasPersistedAccess(url.absoluteString)
    }

    func persistAccess(to url: URL) throws {
        try check(resolver.persistAccess(url.absoluteString))
    }

    func releaseAccess(to url: URL) {
        do {
            try check(resolver.releaseAccess(url.absoluteString))
        } catch {
            Logger.shared.warning("[AndroidDocumentAccess] releasing the access failed: \(error)")
        }
    }

    // MARK: - Private Variables

    private let resolver = DocumentResolver()
    /// The calls block while the other app works, so they stay off Swift's few concurrency threads.
    private let queue = DispatchQueue(label: "com.vpogorelskiy.keep.documents", attributes: .concurrent)

    // MARK: - Constants

    private enum Constants {
        /// The app waits with its own saves while an open document is checked, so a provider can't take forever.
        static let timeLimit: TimeInterval = 30
    }
}

// MARK: - Private Methods

private extension AndroidDocumentAccess {
    /// Runs a call that changes nothing, and stops waiting for it when the task is cancelled or time is up.
    func limited(_ call: @escaping (DocumentResolver) -> DocumentResult) async throws -> DocumentResult {
        let resolver = resolver
        let pending = PendingResult()
        let result = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                pending.start(continuation)
                queue.async { pending.finish(.success(call(resolver))) }
                queue.asyncAfter(deadline: .now() + Constants.timeLimit) {
                    pending.finish(.failure(DocumentAccessError.unavailable(description: "The provider didn't answer")))
                }
            }
        } onCancel: {
            pending.finish(.failure(CancellationError()))
        }
        try check(result)
        return result
    }

    func check(_ result: DocumentResult) throws {
        guard let failure = result.failure else { return }
        Logger.shared.warning("[AndroidDocumentAccess] \(failure): \(result.message)")
        switch failure {
        case "notFound": throw DocumentAccessError.notFound
        case "accessDenied": throw DocumentAccessError.accessDenied
        default: throw DocumentAccessError.unavailable(description: result.message)
        }
    }
}

// MARK: - PendingResult

/// Resumes a continuation with the first of several outcomes.
private final class PendingResult: @unchecked Sendable {
    // MARK: - Public Methods

    func start(_ continuation: CheckedContinuation<DocumentResult, Error>) {
        let early = lock.withLock {
            if outcome == nil {
                self.continuation = continuation
            }
            return outcome
        }
        if let early {
            continuation.resume(with: early)
        }
    }

    func finish(_ result: Result<DocumentResult, Error>) {
        let waiting = lock.withLock {
            guard outcome == nil else { return nil as CheckedContinuation<DocumentResult, Error>? }
            outcome = result
            defer { continuation = nil }
            return continuation
        }
        waiting?.resume(with: result)
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var continuation: CheckedContinuation<DocumentResult, Error>?
    private var outcome: Result<DocumentResult, Error>?
}
