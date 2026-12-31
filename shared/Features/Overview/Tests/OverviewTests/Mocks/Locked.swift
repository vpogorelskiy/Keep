import Foundation

/// A value that the use case mocks share between the test (main thread) and `execute`, which runs off it.
final class Locked<Value>: @unchecked Sendable {
    // MARK: - Constructors

    init(_ value: Value) {
        self.stored = value
    }

    // MARK: - Public Methods

    /// Reads or changes the value in one locked step.
    func withValue<Result>(_ body: (inout Value) -> Result) -> Result {
        lock.lock()
        defer { lock.unlock() }
        return body(&stored)
    }

    // MARK: - Private Variables

    private var stored: Value
    private let lock = NSLock()
}
