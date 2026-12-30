import Analytics
import Foundation

final class SpyAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var collectionEnabledCalls: [Bool] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {}

    func recordError(_ error: Error, metadata: [String: String]) {}

    func setCollectionEnabled(_ enabled: Bool) {
        collectionEnabledCalls.append(enabled)
    }
}
