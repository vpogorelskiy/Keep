import Foundation
#if canImport(os)
import os.log
#else
import SkipFuse
#endif

/// Simple logging utility. Writes to the unified log (subsystem: the app's bundle
/// identifier), and also to a text file once
/// `mirror(toFileAt:)` was called (UI-test launches, so each test gets the app's log attached).
public final class Logger {
    // MARK: - Public Variables

    public static let shared = Logger()

    // MARK: - Constructors

    private init() {
        let subsystem = Self.subsystem(bundleIdentifier: Bundle.main.bundleIdentifier)
        #if canImport(os)
        self.osLog = OSLog(subsystem: subsystem, category: "General")
        #else
        self.androidLog = AndroidLogging.Logger(subsystem: subsystem, category: "General")
        #endif
    }

    // MARK: - Public Methods

    /// Logs a message that only helps while developing.
    public func debug(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(level: .debug, message: message, file: file, function: function, line: line)
    }

    /// Logs an expected event worth a trace, such as an ignored cancellation.
    public func info(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(level: .info, message: message, file: file, function: function, line: line)
    }

    /// Logs a recoverable problem.
    public func warning(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(level: .default, message: message, file: file, function: function, line: line)
    }

    /// Logs a failure.
    public func error(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        log(level: .error, message: message, file: file, function: function, line: line)
    }

    /// Also appends every message, with a timestamp, to the file at `path` (created if missing).
    ///
    /// Used by UI-test launches: `UITestLaunchConfigurator.appLogFilePath`.
    public func mirror(toFileAt path: String) {
        fileQueue.sync {
            let url = URL(fileURLWithPath: path)
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if !FileManager.default.fileExists(atPath: path) {
                FileManager.default.createFile(atPath: path, contents: nil)
            }
            try? mirrorHandle?.close()
            mirrorHandle = try? FileHandle(forWritingTo: url)
            _ = try? mirrorHandle?.seekToEnd()
        }
    }

    /// The unified-log subsystem: the bundle identifier, so the dev, Beta and App Store apps can be told apart.
    static func subsystem(bundleIdentifier: String?) -> String {
        bundleIdentifier ?? Constants.fallbackSubsystem
    }

    /// Waits until queued messages are written to the mirror file.
    func flushMirror() {
        fileQueue.sync {}
    }

    // MARK: - Private Variables

    #if canImport(os)
    private let osLog: OSLog
    #else
    private let androidLog: AndroidLogging.Logger
    #endif
    private let fileQueue = DispatchQueue(label: "keep.logger.file")
    private var mirrorHandle: FileHandle?
    private let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    // MARK: - Constants

    private enum Constants {
        /// Only for a process without a bundle identifier.
        static let fallbackSubsystem = "keep"
    }
}

// MARK: - Private Methods

private extension Logger {
    func log(level: OSLogType, message: String, file: String, function: String, line: Int) {
        let fileName = (file as NSString).lastPathComponent
        let logMessage = "[\(levelString(level))] [\(fileName):\(line)] \(function) - \(message)"

        #if canImport(os)
        os_log("%{public}@", log: osLog, type: level, logMessage)
        #else
        androidLog.log(level: level, logMessage)
        #endif
        writeToMirror(logMessage)

//        #if DEBUG
//        print("[\(levelString(level))] \(logMessage)")
//        #endif
    }

    func writeToMirror(_ message: String) {
        let date = Date()
        fileQueue.async { [self] in
            guard let mirrorHandle else { return }
            let line = "\(timestampFormatter.string(from: date)) \(message)\n"
            try? mirrorHandle.write(contentsOf: Data(line.utf8))
        }
    }

    func levelString(_ level: OSLogType) -> String {
        switch level {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .error: return "ERROR"
        default: return "WARNING"
        }
    }
}
