import HelpApi

/// Records what the transaction form reported to the tips (Help, ADR 0062).
@MainActor
final class MockFeatureTipEventReporter: FeatureTipEventReporting {
    // MARK: - Public Variables

    private(set) var events: [FeatureTipEvent] = []

    // MARK: - Public Methods

    func report(_ event: FeatureTipEvent) {
        events.append(event)
    }
}
