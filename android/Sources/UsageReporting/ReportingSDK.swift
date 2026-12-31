import Foundation

/// The part of Firebase that usage statistics and crash reports need. The app implements it over the Kotlin SDK.
///
/// It decides nothing: ``AndroidAnalyticsService`` calls it only as the user's consent allows.
public protocol ReportingSDK: Sendable {
    /// Whether this build holds Firebase's config. A debug build may have none (ADR 0093).
    var hasConfiguration: Bool { get }

    /// Starts Firebase, which registers an installation with Google. Never call it without consent.
    func start() throws

    /// Turns sending on or off for statistics and crash reports together. Only after ``start()``.
    func setCollectionEnabled(_ enabled: Bool) throws

    /// Resets the statistics ID and deletes everything not sent yet. Only after ``start()``.
    func discardUnsentData() throws

    /// Deletes the files Firebase left behind in an earlier launch. Only while it isn't started.
    func deleteStoredData() throws

    func logEvent(
        _ name: String,
        parameters: [String: String]
    ) throws

    /// Reports an error that didn't crash the app.
    func record(_ report: ErrorReport) throws
}

/// All that leaves the device about an error.
public struct ErrorReport: Equatable, Sendable {
    // MARK: - Public Variables

    public let domain: String
    public let code: Int
    public let metadata: [String: String]

    // MARK: - Constructors

    public init(
        domain: String,
        code: Int,
        metadata: [String: String]
    ) {
        self.domain = domain
        self.code = code
        self.metadata = metadata
    }
}

/// A call into Firebase failed; `reason` is for the log only.
public struct ReportingSDKError: Error, Equatable, Sendable {
    // MARK: - Public Variables

    public let reason: String

    // MARK: - Constructors

    public init(reason: String) {
        self.reason = reason
    }
}
