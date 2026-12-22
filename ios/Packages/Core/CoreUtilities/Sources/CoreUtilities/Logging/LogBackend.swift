import Foundation

/// How serious a log line is.
public enum LogLevel: Sendable {
    case debug
    case info
    case warning
    case error
}

/// Where ``Logger`` sends its lines. The platform's own log (the unified log on iOS) is a backend that the
/// app's composition root installs at launch.
public protocol LogBackend: Sendable {
    /// Writes one line, already formatted with its level, file and line.
    func write(
        _ message: String,
        level: LogLevel
    )
}

/// Writes each line to standard error. ``Logger`` uses it until a platform backend is installed.
public final class StandardErrorLogBackend: LogBackend, @unchecked Sendable {
    // MARK: - Constructors

    /// `output` is where lines go; the default is standard error.
    public init(output: FileHandle = .standardError) {
        self.output = output
    }

    // MARK: - Public Methods

    public func write(
        _ message: String,
        level: LogLevel
    ) {
        lock.lock()
        defer { lock.unlock() }
        // A failed write to standard error has nowhere left to be reported.
        try? output.write(contentsOf: Data((message + "\n").utf8))
    }

    // MARK: - Private Variables

    private let output: FileHandle
    private let lock = NSLock()
}
