import Analytics
import Foundation

/// An `AnalyticsService` that keeps the events it was given, so tests can assert on them.
final class RecordingAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    var events: [AnalyticsEvent] {
        lock.withLock { recorded }
    }

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        lock.withLock { recorded.append(event) }
    }

    func recordError(_ error: Error, metadata: [String: String]) {}

    func setCollectionEnabled(_ enabled: Bool) {}

    // MARK: - Private Variables

    private let lock = NSLock()
    private var recorded: [AnalyticsEvent] = []
}
