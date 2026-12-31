import CoreUI
import Foundation
import SkipFuse
import SwiftUI

/// A logger for the Keep module.
let logger: Logger = Logger(subsystem: "com.vpogorelskiy.keep", category: "Keep")

/// Where the shared packages' log lines go (`AndroidLogBackend`). Declared here because `Logger` there is CoreUtilities'.
let sharedCodeLogger: Logger = Logger(subsystem: "com.vpogorelskiy.keep", category: "General")

/// The shared top-level view for the app, loaded from the platform-specific App delegates below.
///
/// The default implementation merely loads the `ContentView` for the app and logs a message.
/* SKIP @bridge */public struct KeepRootView : View {
    /* SKIP @bridge */public init() {
    }

    public var body: some View {
        MainTabView()
            .environment(\.platformPresenters, AndroidPlatformPresenters())
            .task {
                await AndroidLaunchTasks.shared.run()
            }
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
    }

    /* SKIP @bridge */public func onDestroy() {
        logger.debug("onDestroy")
    }

    /* SKIP @bridge */public func onLowMemory() {
        logger.debug("onLowMemory")
    }
}
