public extension AsyncStream where Element: Equatable & Sendable {
    /// Calls `action` for each value that differs from the one before it, until the calling task is cancelled.
    ///
    /// The first value is the state at the start, not a change, so it only sets what the next one is compared
    /// with. For a reader that reloads by itself and only needs to know when.
    @MainActor
    func forEachChange(_ action: @MainActor () -> Void) async {
        var previous: Element?
        for await value in self {
            if let previous, previous != value {
                action()
            }
            previous = value
        }
    }
}
