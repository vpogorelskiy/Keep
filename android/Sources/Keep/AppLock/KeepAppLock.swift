import AppLock
import CoreUI
import FactoryKit
import SkipFuse
import SwiftUI

/// App lock as the activity's Kotlin code (`AppLockWindow.kt`) sees it (ADR 0090).
///
/// Every call comes from the main thread, and its answer is up to date when it returns: the lock is up before the
/// activity draws or the recents screen takes its picture.
/* SKIP @bridge */public final class KeepAppLock: Sendable {
    /* SKIP @bridge */public static let shared = KeepAppLock()

    private init() {}

    /// Reads the stored option, which locks when it's on, and reports every later change of what the two questions
    /// below answer. Only the first call does something.
    /* SKIP @bridge */public func start(onChange: @escaping () -> Void) {
        MainActor.assumeIsolated {
            guard controller.onStateChange == nil else { return }
            Container.shared.deviceAuthenticator.register {
                MainActor.assumeIsolated { AndroidDeviceAuthenticator() }
            }
            controller.onStateChange = { _ in onChange() }
            controller.onEnabledChange = { _ in onChange() }
            controller.start()
        }
    }

    /// Whether the lock window has to be up, with the lock screen or the privacy cover.
    /* SKIP @bridge */public func isCovering() -> Bool {
        MainActor.assumeIsolated { controller.state != .unlocked }
    }

    /// Whether App lock is on, locked or not.
    /* SKIP @bridge */public func isEnabled() -> Bool {
        MainActor.assumeIsolated { controller.isEnabled }
    }

    /* SKIP @bridge */public func activityDidResume() {
        MainActor.assumeIsolated {
            // The screen lock or the fingerprints may have changed in Android's settings.
            controller.refreshAvailability()
            controller.sceneDidChange(to: .active)
        }
    }

    /* SKIP @bridge */public func activityDidPause() {
        MainActor.assumeIsolated { controller.sceneDidChange(to: .inactive) }
    }

    /* SKIP @bridge */public func activityDidStop() {
        MainActor.assumeIsolated { controller.sceneDidChange(to: .background) }
    }

    @MainActor private var controller: AppLockController { Container.shared.appLockController() }
}

/// What the lock window draws: the lock screen or the privacy cover.
/* SKIP @bridge */public struct KeepLockView: View {
    /* SKIP @bridge */public init() {}

    public var body: some View {
        AppLockRootView(controller: Container.shared.appLockController())
            .environment(\.appInfo, .android)
    }
}
