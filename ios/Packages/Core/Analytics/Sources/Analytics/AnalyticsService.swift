import Foundation

/// An analytics event: a name and string parameters.
public struct AnalyticsEvent: Equatable, Sendable {
    // MARK: - Public Variables

    public let name: String
    public let parameters: [String: String]

    // MARK: - Constructors

    public init(name: String, parameters: [String: String] = [:]) {
        self.name = name
        self.parameters = parameters
    }
}

/// Receives analytics events and error reports.
///
/// Implementations decide where they go. `setCollectionEnabled(_:)` follows the user's consent.
public protocol AnalyticsService: Sendable {
    func track(_ event: AnalyticsEvent)
    func recordError(_ error: Error, metadata: [String: String])
    func setCollectionEnabled(_ enabled: Bool)
}

// MARK: - Convenience

extension AnalyticsService {
    /// Tracks that a failure happened and records the error.
    ///
    /// Only the error's type name goes into the analytics event, never its message.
    public func trackError(
        layer: AnalyticsErrorLayer,
        error: Error,
        entityType: AnalyticsEntityType? = nil,
        operation: AnalyticsOperation? = nil
    ) {
        var metadata: [String: String] = ["layer": layer.rawValue]
        if let entityType { metadata["entity_type"] = entityType.rawValue }
        if let operation { metadata["operation"] = operation.rawValue }

        track(.errorOccurred(
            layer: layer,
            errorType: String(describing: type(of: error)),
            entityType: entityType,
            operation: operation
        ))
        recordError(error, metadata: metadata)
    }
}
