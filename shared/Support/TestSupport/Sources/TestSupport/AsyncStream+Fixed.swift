import Foundation

public extension AsyncStream {
    /// A stream that yields `value` once and finishes, like Combine's `Just`.
    static func just(_ value: Element) -> AsyncStream {
        AsyncStream { continuation in
            continuation.yield(value)
            continuation.finish()
        }
    }

    /// A stream that finishes without a value, like Combine's `Empty`.
    static func finished() -> AsyncStream {
        AsyncStream { $0.finish() }
    }
}
