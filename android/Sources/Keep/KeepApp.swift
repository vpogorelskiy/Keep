import ActionAnalytics
import Analytics
import Assets
import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import IntroGuide
import IntroGuideApi
import SharedAccess
import SharedAccessApi
import SkipFuse
import SwiftUI

/// A logger for the Keep module.
let logger = SkipFuse.Logger(subsystem: "com.vpogorelskiy.keep", category: "Keep")

/// Where the shared packages' log lines go (`AndroidLogBackend`). Declared here because `Logger` there is CoreUtilities'.
let sharedCodeLogger = SkipFuse.Logger(subsystem: "com.vpogorelskiy.keep", category: "General")

/// The shared top-level view for the app, loaded from the platform-specific App delegates below.
///
/// The default implementation merely loads the `ContentView` for the app and logs a message.
/* SKIP @bridge */public struct KeepRootView : View {
    /* SKIP @bridge */public init() {
    }

    public var body: some View {
        content
            .viewActionAnalyticsHandler { action in
                ViewActionAnalyticsMapper.event(for: action).map { Container.shared.analyticsService().track($0) }
            }
            .environment(\.analyticsService, Container.shared.analyticsService())
            .environment(\.platformPresenters, AndroidPlatformPresenters())
            .environment(\.appInfo, appInfo)
            .environment(\.openURL, .android)
            .preferredColorScheme(AppColorScheme(rawValue: storedTheme)?.colorScheme)
            .task {
                await AndroidLaunchTasks.shared.run()
            }
    }

    /// The first-launch intro takes the tabs' place instead of lying over them: a sheet would cover it, and TalkBack would
    /// reach the tabs behind it. As on iOS, the recovery screen comes first.
    @ViewBuilder private var content: some View {
        if introGuide.isPending && !recovery.isShowing {
            Container.shared.introGuideViewsFactory().makeIntroGuideView()
        } else {
            MainTabView()
        }
    }

    private var introGuide: any IntroGuideStatusProviding { Container.shared.introGuideStatus() }
    private var recovery: any DocumentRecoveryHandling { Container.shared.documentRecoveryViewModel() }

    @AppStorage("appColorScheme") private var storedTheme = "system"
    @State private var appInfo = AppInfo.android
}

extension AppInfo {
    /// The installed app's name, version and icon.
    static var android: AppInfo {
        AppInfo(
            name: AppConstants.name,
            shortVersion: InstalledVersion().name(),
            build: InstalledVersion().build(),
            icon: Image("AppIcon", bundle: .module)
        )
    }
}

/// Global application delegate functions.
///
/// These functions can update a shared observable object to communicate app state changes to interested views.
/* SKIP @bridge */public final class KeepAppDelegate : Sendable {
    /* SKIP @bridge */public static let shared = KeepAppDelegate()

    private init() {
    }

    /* SKIP @bridge */public func onInit() {
        AndroidLogBackend.install()
        DeviceLocale.applyToFormatting()
        logger.debug("onInit")
    }

    /* SKIP @bridge */public func onLaunch() {
        logger.debug("onLaunch")
        // Before the first screen is drawn, so its events are counted. Not in `onInit`: an alarm's process doesn't need it.
        MainActor.assumeIsolated { Container.shared.analyticsConsentController().start() }
    }

    /* SKIP @bridge */public func onResume() {
        logger.debug("onResume")
        DeviceLocale.applyToFormatting()
        Task { @MainActor in AndroidLaunchTasks.shared.appResumed() }
    }

    /* SKIP @bridge */public func onPause() {
        logger.debug("onPause")
        Task { @MainActor in AndroidLaunchTasks.shared.appPaused() }
    }

    /* SKIP @bridge */public func onStop() {
        logger.debug("onStop")
        // Views can't be relied on to notice: with App lock on they stand still from now on (ADR 0090).
        #if os(Android)
        NotificationCenter.default.post(name: .appDidEnterBackground, object: nil)
        #endif
    }

    /* SKIP @bridge */public func onDestroy() {
        logger.debug("onDestroy")
    }

    /* SKIP @bridge */public func onLowMemory() {
        logger.debug("onLowMemory")
    }
}
