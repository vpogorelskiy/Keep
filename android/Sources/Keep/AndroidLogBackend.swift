import CoreUtilities

/// The shared code's log output on Android: logcat (ADR 0081; iOS has `OSLogBackend` in Integration).
final class AndroidLogBackend: LogBackend, @unchecked Sendable {
    // MARK: - Public Methods

    /// Makes logcat the backend of the shared `Logger`. Call it first thing at launch: until then its lines go to
    /// standard error, which Android drops.
    static func install() {
        Logger.shared.use(AndroidLogBackend())
    }

    func write(
        _ message: String,
        level: LogLevel
    ) {
        switch level {
        case .debug: sharedCodeLogger.debug("\(message)")
        case .info: sharedCodeLogger.info("\(message)")
        case .warning: sharedCodeLogger.warning("\(message)")
        case .error: sharedCodeLogger.error("\(message)")
        }
    }
}
