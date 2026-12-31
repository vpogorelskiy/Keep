import CoreUtilities
import FactoryKit
import Foundation

extension Container {
    public var analyticsService: Factory<any AnalyticsService> {
        self {
            #if DEBUG
            ConsoleAnalyticsService()
            #else
            NoOpAnalyticsService()
            #endif
        }
        .singleton
    }

    /// The user's answer to "Share usage statistics" (ADR 0050). Started before the first
    /// frame: by `AppLaunchTasks.runBeforeFirstFrame()` on iOS, by `KeepAppDelegate.onLaunch()` on Android.
    public var analyticsConsentController: Factory<AnalyticsConsentController> {
        self { MainActor.assumeIsolated { AnalyticsConsentController(deps: ContainerAnalyticsConsentControllerDeps()) } }
            .singleton
    }
}

// MARK: - ContainerAnalyticsConsentControllerDeps

private struct ContainerAnalyticsConsentControllerDeps: AnalyticsConsentControllerDeps {
    var storage: UserDefaultsStorageProtocol {
        Container.shared.userDefaultsStorage()
    }

    var analyticsService: any AnalyticsService {
        Container.shared.analyticsService()
    }
}
