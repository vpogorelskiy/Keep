import Analytics
import Foundation

final class MockAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var events: [AnalyticsEvent] = []
    private(set) var errorMetadata: [[String: String]] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        errorMetadata.append(metadata)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}
