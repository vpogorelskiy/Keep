import CoreUtilities
import Foundation
import os

/// `Logger`'s output on iOS: the unified log.
///
/// The subsystem is the app's bundle identifier, so the dev, Beta and App Store apps can be told apart.
public final class OSLogBackend: LogBackend, @unchecked Sendable {
    // MARK: - Constructors

    init(bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        osLog = OSLog(subsystem: Self.subsystem(bundleIdentifier: bundleIdentifier), category: Constants.category)
    }

    // MARK: - Public Methods

    /// Makes the unified log the backend of ``Logger/shared``, once.
    ///
    /// Call it first thing at launch, and from every entry point that can start the process without the app's
    /// `init` (the App Intents' ``IntentEntryPoints``).
    public static func install() {
        _ = installed
    }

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

    public func write(
        _ message: String,
        level: LogLevel
    ) {
        os_log("%{public}@", log: osLog, type: Self.type(for: level), message)
    }

    // MARK: - Private Variables

    private let osLog: OSLog
    private static let installed: Void = {
        CoreUtilities.Logger.shared.use(OSLogBackend())
    }()

    // MARK: - Constants

    private enum Constants {
        static let category = "General"
        static let fallbackSubsystem = "keep"
    }
}
