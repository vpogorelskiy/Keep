import Analytics

final class MockAnalyticsService: AnalyticsService, @unchecked Sendable {
    // MARK: - Public Variables

    private(set) var recordedErrors: [Error] = []

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {}

    func recordError(_ error: Error, metadata: [String: String]) {
        recordedErrors.append(error)
    }

    func setCollectionEnabled(_ enabled: Bool) {}
}
