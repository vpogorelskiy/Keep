#if canImport(UIKit)
import UIKit

/// `UIApplication` background tasks. iOS gives them some time (often about 30 s, not guaranteed);
/// when it runs out the task ends, and work left over is picked up on the next launch where the
/// caller supports that (Siri drafts).
@MainActor
public final class UIApplicationBackgroundTasks: BackgroundTaskExtending {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Asks iOS for background time and returns the closure that ends it.
    ///
    /// The closure can be called more than once, and after the time has run out.
    public func begin(name: String) -> () -> Void {
        let task = BackgroundTask()
        task.identifier = UIApplication.shared.beginBackgroundTask(withName: name) {
            MainActor.assumeIsolated { task.end() }
        }
        if task.identifier == .invalid {
            Logger.shared.info("[BackgroundTasks] No background time for \(name); the work may stop when suspended")
        }
        return { task.end() }
    }
}

// MARK: - Private Types

/// One background task's identifier, shared by the expiration handler and the caller's end call.
@MainActor
private final class BackgroundTask {
    var identifier = UIBackgroundTaskIdentifier.invalid

    func end() {
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
    }
}
#else

/// Stand-in where there is no `UIApplication`: Android has no intents to keep alive yet.
@MainActor
public final class UIApplicationBackgroundTasks: BackgroundTaskExtending {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func begin(name: String) -> () -> Void {
        // Nothing was started, so there is nothing to end.
        return { }
    }
}
#endif
