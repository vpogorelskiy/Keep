import Analytics

final class SpyAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var events: [AnalyticsEvent] = []

    var errorEvents: [AnalyticsEvent] { events.filter { $0.name == "error_occurred" } }

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {}

    func setCollectionEnabled(_ enabled: Bool) {}
}
