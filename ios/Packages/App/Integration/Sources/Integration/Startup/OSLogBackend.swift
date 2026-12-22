import CoreUtilities
import Foundation
import os

/// `Logger`'s output on iOS: the unified log.
///
/// The subsystem is the app's bundle identifier, so the dev, Beta and App Store apps can be told apart.
final class OSLogBackend: LogBackend, @unchecked Sendable {
    // MARK: - Constructors

    init(bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        osLog = OSLog(subsystem: Self.subsystem(bundleIdentifier: bundleIdentifier), category: Constants.category)
    }

    // MARK: - Public Methods

    /// The bundle identifier, or a fixed name for a process without one.
    static func subsystem(bundleIdentifier: String?) -> String {
        bundleIdentifier ?? Constants.fallbackSubsystem
    }

    static func type(for level: LogLevel) -> OSLogType {
        switch level {
        case .debug: return .debug
        case .info: return .info
        case .warning: return .default
        case .error: return .error
        }
    }

    func write(
        _ message: String,
        level: LogLevel
    ) {
        os_log("%{public}@", log: osLog, type: Self.type(for: level), message)
    }

    // MARK: - Private Variables

    private let osLog: OSLog

    // MARK: - Constants

    private enum Constants {
        static let category = "General"
        static let fallbackSubsystem = "keep"
    }
}
