import Analytics
import Foundation

final class SpyAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var events: [AnalyticsEvent] = []
    private(set) var recordedErrors: [Error] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        recordedErrors.append(error)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}
