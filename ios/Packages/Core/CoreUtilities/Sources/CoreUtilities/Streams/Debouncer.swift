import Foundation

/// Runs an action once a burst of triggers has been quiet for a while.
///
/// A pending action survives releasing the debouncer, so the owner calls ``cancel()`` when it stops.
@MainActor
public final class Debouncer {
    // MARK: - Constructors

    /// - Parameters:
    ///   - delay: How long after the last trigger the action runs.
    ///   - action: What to run, on the main actor.
    public init(
        delay: Duration,
        action: @escaping @MainActor () -> Void
    ) {
        self.delay = delay
        self.action = action
    }

    // MARK: - Public Methods

    /// Starts the delay, again when it was already running.
    public func trigger() {
        pending?.cancel()
        pending = Task { [delay, action] in
            // The sleep fails only when a newer trigger or `cancel()` ended it.
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            action()
        }
    }

    /// Drops a pending action.
    public func cancel() {
        pending?.cancel()
        pending = nil
    }

    // MARK: - Private Variables

    private let delay: Duration
    private let action: @MainActor () -> Void
    private var pending: Task<Void, Never>?
}
