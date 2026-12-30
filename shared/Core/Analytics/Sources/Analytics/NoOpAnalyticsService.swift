import Foundation

/// Drops every analytics event.
public struct NoOpAnalyticsService: AnalyticsService {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func track(_ event: AnalyticsEvent) {}

    public func recordError(_ error: Error, metadata: [String: String]) {}

    public func setCollectionEnabled(_ enabled: Bool) {}
}
