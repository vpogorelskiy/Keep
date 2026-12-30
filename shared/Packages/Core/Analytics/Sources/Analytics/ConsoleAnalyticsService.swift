import CoreUtilities
import Foundation

/// Prints analytics events to the console, for Debug builds.
public struct ConsoleAnalyticsService: AnalyticsService {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func track(_ event: AnalyticsEvent) {
        let paramsString = event.parameters.isEmpty
            ? ""
            : " " + event.parameters.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ", ")
        Logger.shared.debug("[Analytics] \(event.name)\(paramsString)")
    }

    public func recordError(_ error: Error, metadata: [String: String]) {
        let metaString = metadata.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: ", ")
        Logger.shared.error("[Analytics] error: \(error) [\(metaString)]")
    }

    public func setCollectionEnabled(_ enabled: Bool) {
        Logger.shared.debug("[Analytics] collection enabled: \(enabled)")
    }
}
