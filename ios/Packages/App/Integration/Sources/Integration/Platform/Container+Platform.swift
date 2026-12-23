import CoreUtilities
import FactoryKit

extension Container {
    /// Background time after an intent answers (Siri entries, Apple Pay payments).
    var backgroundTaskExtender: Factory<any BackgroundTaskExtending> {
        self { MainActor.assumeIsolated { UIApplicationBackgroundTasks() } }
    }

    /// Whether the device is online; one monitor for the whole app.
    var connectivityService: Factory<any ConnectivityService> {
        self { NetworkReachability() }.singleton
    }
}
