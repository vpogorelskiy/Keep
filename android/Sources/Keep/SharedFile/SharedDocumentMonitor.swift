import CoreUtilities
import Foundation

/// Asks for a check of the open shared document while the app is in the foreground.
///
/// Another device's changes arrive as a changed document. Some providers report that at once, others never, so it
/// also asks at a fixed interval.
@MainActor
final class SharedDocumentMonitor {
    // MARK: - Constructors

    init(check: @escaping @MainActor () async -> Void) {
        self.check = check
    }

    // MARK: - Public Methods

    /// Starts watching the document at `url`, or does nothing when it already does.
    func start(url: URL) {
        guard url != watchedURL else { return }
        stop()
        watchedURL = url
        let (requests, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        let result = resolver.observe(url.absoluteString) { continuation.yield() }
        if let failure = result.failure {
            Logger.shared.info("[SharedDocumentMonitor] no change reports, \(failure): \(result.message)")
        }
        timerTask = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Constants.interval)
                } catch {
                    return
                }
                continuation.yield()
            }
        }
        checkTask = Task { [check] in
            for await _ in requests {
                await check()
                // One save makes several reports.
                do {
                    try await Task.sleep(for: Constants.pause)
                } catch {
                    return
                }
            }
        }
    }

    func stop() {
        watchedURL = nil
        resolver.stopObserving()
        timerTask?.cancel()
        checkTask?.cancel()
    }

    // MARK: - Private Variables

    private let check: @MainActor () async -> Void
    private let resolver = DocumentResolver()
    private var watchedURL: URL?
    private var timerTask: Task<Void, Never>?
    private var checkTask: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static var interval: Duration { .seconds(30) }
        static var pause: Duration { .seconds(1) }
    }
}
