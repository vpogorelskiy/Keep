import Foundation

/// Simple logging utility. Sends each line to a ``LogBackend`` (the platform's log, installed once at launch
/// with ``use(_:)``; standard error until then), and also to a text file once
/// ``mirror(toFileAt:)`` was called (UI-test launches, so each test gets the app's log attached).
public final class Logger {
    // MARK: - Public Variables

    public static let shared = Logger()

    // MARK: - Constructors

    convenience init() {
        self.init(backend: StandardErrorLogBackend())
    }

    init(backend: any LogBackend) {
        self.backend = backend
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
        log(level: .warning, message: message, file: file, function: function, line: line)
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

    /// Sends the lines from now on to `backend`.
    ///
    /// Call it once, first thing at launch, before other work logs. Tests make their own `Logger` instead of
    /// replacing the shared one's backend, because test classes run in parallel.
    public func use(_ backend: any LogBackend) {
        backendLock.lock()
        defer { backendLock.unlock() }
        self.backend = backend
    }

    /// Where lines go now.
    func currentBackend() -> any LogBackend {
        backendLock.lock()
        defer { backendLock.unlock() }
        return backend
    }

    /// Waits until queued messages are written to the mirror file.
    func flushMirror() {
        fileQueue.sync {}
    }

    // MARK: - Private Variables

    private var backend: any LogBackend
    private let backendLock = NSLock()
    private let fileQueue = DispatchQueue(label: "keep.logger.file")
    private var mirrorHandle: FileHandle?
    private let timestampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}

// MARK: - Private Methods

private extension Logger {
    func log(level: LogLevel, message: String, file: String, function: String, line: Int) {
        let fileName = (file as NSString).lastPathComponent
        let logMessage = "[\(levelString(level))] [\(fileName):\(line)] \(function) - \(message)"

        currentBackend().write(logMessage, level: level)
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

    func levelString(_ level: LogLevel) -> String {
        switch level {
        case .debug: return "DEBUG"
        case .info: return "INFO"
        case .error: return "ERROR"
        case .warning: return "WARNING"
        }
    }
}
