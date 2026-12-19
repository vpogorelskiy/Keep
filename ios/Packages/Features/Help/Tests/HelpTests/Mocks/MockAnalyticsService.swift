import Analytics

final class MockAnalyticsService: AnalyticsService, @unchecked Sendable {
    private(set) var events: [AnalyticsEvent] = []
    private(set) var recordedErrors: [Error] = []

    func track(_ event: AnalyticsEvent) {
        events.append(event)
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        recordedErrors.append(error)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}
