#if os(iOS)
import Analytics
import CoreUtilities
import SwiftUI
import UIKit

/// Shows the lock screen and the privacy cover in a window of its own.
///
/// The window sits above the app's window and everything presented in it, such as sheets and alerts
/// (ADR 0035). It is hidden while unlocked, so it never takes touches or VoiceOver focus then.
@MainActor
public final class AppLockWindowPresenter {
    // MARK: - Constructors

    init(
        controller: AppLockController,
        analytics: any AnalyticsService
    ) {
        self.controller = controller
        self.analytics = analytics
    }

    // MARK: - Public Methods

    /// Creates the window in the app's scene and starts following the lock state. Later calls are
    /// ignored, so the root view can call it every time it appears.
    public func attach(to scene: UIWindowScene) {
        guard window == nil else { return }
        let rootView = AppLockRootView(controller: controller)
            .environment(\.analyticsService, analytics)
        let hostingController = UIHostingController(rootView: rootView)
        hostingController.view.backgroundColor = .clear
        // VoiceOver stays inside the cover while it's up.
        hostingController.view.accessibilityViewIsModal = true

        let window = UIWindow(windowScene: scene)
        // Above the app's window and everything it presents (sheets and alerts present inside it),
        // below the status bar: windows above it drop out of the accessibility tree.
        window.windowLevel = .statusBar - 1
        window.backgroundColor = .clear
        window.rootViewController = hostingController
        window.isHidden = true
        self.window = window

        Logger.shared.info("[AppLock] Window attached")
        // Synchronous, like the handler: the cover is up before the app switcher snapshot.
        controller.onStateChange = { [weak self] state in
            self?.show(state)
        }
        show(controller.state)
    }

    /// The scene became active. SwiftUI makes the app's own window key while the scene connects, which
    /// can be after the lock window took key status at launch; take it back while locked.
    public func sceneDidBecomeActive() {
        guard let window, controller.state == .locked, !window.isKeyWindow else { return }
        Logger.shared.info("[AppLock] Taking key status back from the app's window")
        show(.locked)
    }

    // MARK: - Private Variables

    private let controller: AppLockController
    private let analytics: any AnalyticsService
    private var window: UIWindow?
    /// The app's key window before the lock took over; it gets key status back on unlock.
    private weak var appKeyWindow: UIWindow?
}

// MARK: - Private Methods

private extension AppLockWindowPresenter {
    func show(_ state: AppLockState) {
        guard let window else { return }
        switch state {
        case .unlocked:
            window.isHidden = true
            appKeyWindow?.makeKey()
            appKeyWindow = nil
        case .privacyCovered:
            // Only covers; key status and the keyboard stay with the app (Control Center, app switcher).
            window.isHidden = false
        case .locked:
            if let keyWindow = window.windowScene?.keyWindow, keyWindow !== window {
                appKeyWindow = keyWindow
                // The keyboard would otherwise stay up over the lock screen. Typed text is kept.
                keyWindow.endEditing(true)
            }
            window.makeKeyAndVisible()
        }
    }
}
#endif
