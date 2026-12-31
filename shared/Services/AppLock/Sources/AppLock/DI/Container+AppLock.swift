import Analytics
import AppLockApi
import CoreUI
import CoreUtilities
import FactoryKit

public extension Container {
    /// The one App lock controller; `start()` runs from `AppLaunchTasks.runBeforeFirstFrame()`.
    var appLockController: Factory<AppLockController> {
        self { MainActor.assumeIsolated { AppLockController(deps: ContainerAppLockControllerDeps()) } }
            .singleton
    }

    var appLockSettings: Factory<any AppLockSettingsManaging> {
        self { MainActor.assumeIsolated { self.appLockController() as any AppLockSettingsManaging } }
    }

    #if os(iOS)
    var appLockWindowPresenter: Factory<AppLockWindowPresenter> {
        self {
            MainActor.assumeIsolated {
                AppLockWindowPresenter(controller: self.appLockController(), analytics: self.analyticsService())
            }
        }
        .singleton
    }
    #endif

    /// Android's composition root registers its own, before the controller is first used.
    var deviceAuthenticator: Factory<any DeviceAuthenticating> {
        self {
            MainActor.assumeIsolated {
                #if os(iOS)
                #if DEBUG
                if let mode = UITestLaunchConfigurator.appLockMode.flatMap(UITestDeviceAuthenticator.Mode.init) {
                    return UITestDeviceAuthenticator(mode: mode) as any DeviceAuthenticating
                }
                #endif
                return LocalDeviceAuthenticator() as any DeviceAuthenticating
                #else
                preconditionFailure("The app registers no DeviceAuthenticating: it can't be unlocked")
                #endif
            }
        }
        .singleton
    }
}

@MainActor
private struct ContainerAppLockControllerDeps: AppLockControllerDeps {
    var authenticator: any DeviceAuthenticating { Container.shared.deviceAuthenticator() }
    var storage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var clock: any AppLockClock { ContinuousUptimeClock() }
}
