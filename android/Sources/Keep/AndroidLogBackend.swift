import protocol CoreUtilities.LogBackend
import enum CoreUtilities.LogLevel
import SkipFuse

/// The shared code's log output on Android: logcat (ADR 0081; iOS has `OSLogBackend` in Integration).
final class AndroidLogBackend: LogBackend, @unchecked Sendable {
    // MARK: - Public Methods

    /// Makes logcat the backend of the shared `Logger`. Call it first thing at launch: until then its lines go to
    /// standard error, which Android drops.
    static func install() {
        CoreUtilities.Logger.shared.use(AndroidLogBackend())
    }

    func write(
        _ message: String,
        level: LogLevel
    ) {
        switch level {
        case .debug: log.debug("\(message)")
        case .info: log.info("\(message)")
        case .warning: log.warning("\(message)")
        case .error: log.error("\(message)")
        }
    }

    // MARK: - Private Variables

    private let log = SkipFuse.Logger(subsystem: "com.vpogorelskiy.keep", category: "General")
}
