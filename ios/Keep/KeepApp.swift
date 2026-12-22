import Analytics
import CoreUI
import CoreUtilities
import FactoryKit
import Integration
import SwiftUI

@main
struct KeepApp: App {
    init() {
        // First, so nothing logs before the unified log is the logger's backend.
        PlatformBackends.install()
        #if DEBUG
        // UI tests (always a Debug build) collect the app's log per test.
        if let logFilePath = UITestLaunchConfigurator.appLogFilePath {
            CoreUtilities.Logger.shared.mirror(toFileAt: logFilePath)
        }
        #endif
        // No `FirebaseApp.configure()` here: Firebase starts only after the user chooses Share
        // (`FirebaseAnalyticsService.setCollectionEnabled(true)`, ADR 0050).
        configureAnalytics()
        UITestLaunchConfigurator.applyIfNeeded()
        UITestApplePaySeeder.seedIfNeeded()
        // Before launch finishes, so a tap on a draft notification that launched the app arrives.
        Container.shared.draftNotificationRouter().start()
        let launchTasks = Container.shared.appLaunchTasks()
        launchTasks.runBeforeFirstFrame()
        Task { await launchTasks.run() }
    }

    // MARK: - Public Methods

    var body: some Scene {
        WindowGroup {
            Container.shared.appRootViewFactory().makeAppRootView()
        }
    }
}

// MARK: - Private Methods

private extension KeepApp {
    func configureAnalytics() {
        let args = CommandLine.arguments
        let killSwitch = args.contains(AppLaunchArguments.uiTesting)
            || args.contains(AppLaunchArguments.disableAnalytics)

        if killSwitch {
            Container.shared.analyticsService().setCollectionEnabled(false)
        } else {
            Container.shared.analyticsService.register { FirebaseAnalyticsService() }
        }
    }
}
