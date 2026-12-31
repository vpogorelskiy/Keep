import Analytics
import AppLockApi
import Assets
import CoreUI
import CoreUtilities
import SwiftUI

/// The lock screen (Penpot "Navigation & Settings" › "App Lock"): app icon, a title and an Unlock
/// button. Face ID starts by itself when the app becomes active; the button asks again.
struct AppLockScreen: View {
    // MARK: - Constructors

    init(
        method: AppLockMethod?,
        isAuthenticating: Bool,
        onUnlock: @escaping () -> Void
    ) {
        self.method = method
        self.isAuthenticating = isAuthenticating
        self.onUnlock = onUnlock
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: Spacing.xxs) {
                AppIconView()
                    .padding(.bottom, Spacing.md)
                Text(Strings.AppLock.title)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.Text.primary)
                Text(Strings.AppLock.subtitle)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer()
            PrimaryActionButton(
                unlockTitle,
                icon: unlockIcon,
                isEnabled: !isAuthenticating,
                action: onUnlock
            )
            .accessibilityIdentifier(UITestIdentifiers.AppLock.unlockButton)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.Background.grouped.ignoresSafeArea())
        // `.contain` keeps the button's own identifier; on a plain container the screen's would win.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.AppLock.screen)
        .trackScreen(.appLock)
    }

    // MARK: - Private Variables

    private let method: AppLockMethod?
    private let isAuthenticating: Bool
    private let onUnlock: () -> Void

    private var unlockTitle: String {
        switch method {
        case .faceID: Strings.AppLock.unlockWithFaceID
        case .touchID: Strings.AppLock.unlockWithTouchID
        case .opticID: Strings.AppLock.unlockWithOpticID
        // Android's own prompt names the method (design/android.md).
        case .fingerprint, .face, .biometrics, .passcode, nil: Strings.AppLock.unlock
        }
    }

    private var unlockIcon: String {
        switch method {
        case .faceID, .face: Icons.AppLock.faceID
        case .touchID, .fingerprint, .biometrics: Icons.AppLock.touchID
        case .opticID: Icons.AppLock.opticID
        case .passcode, nil: Icons.AppLock.passcode
        }
    }
}

/// The app's own icon with rounded corners, as on the About screen.
struct AppIconView: View {
    // MARK: - UI Structure

    var body: some View {
        if let icon = appInfo.icon {
            icon
                .resizable()
                .scaledToFit()
                .frame(width: Constants.size, height: Constants.size)
                .clipShape(shape)
                .overlay(shape.stroke(AppColors.separator, lineWidth: Constants.outlineWidth))
                .accessibilityHidden(true)
        }
    }

    // MARK: - Private Variables

    @Environment(\.appInfo)
    private var appInfo

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Constants.cornerRadius, style: .continuous)
    }

    // MARK: - Constants

    private enum Constants {
        static let size: CGFloat = 96
        static let cornerRadius: CGFloat = 22
        static let outlineWidth: CGFloat = 1
    }
}

/// The app-switcher cover (Penpot "App Lock — App Switcher"): the app icon on the plain grouped
/// background. Opaque on purpose: a blur of the app's own window isn't captured in the app-switcher
/// snapshot anyway, and nothing under the cover should be readable.
struct PrivacyCoverView: View {
    // MARK: - UI Structure

    var body: some View {
        ZStack {
            AppColors.Background.grouped
            AppIconView()
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.AppLock.privacyCover)
    }
}

/// What the App lock window shows for each state.
public struct AppLockRootView: View {
    // MARK: - Constructors

    public init(controller: AppLockController) {
        self.controller = controller
    }

    // MARK: - UI Structure

    public var body: some View {
        content
            // A window of its own doesn't inherit the theme `AppRootView` applies.
            .preferredColorScheme(AppColorScheme(rawValue: storedThemeRaw)?.colorScheme)
    }

    @ViewBuilder private var content: some View {
        switch controller.state {
        case .locked:
            AppLockScreen(
                method: controller.availability.method,
                isAuthenticating: controller.isAuthenticating
            ) {
                Task { await controller.unlock() }
            }
        case .privacyCovered:
            PrivacyCoverView()
        case .unlocked:
            Color.clear
        }
    }

    // MARK: - Private Variables

    private let controller: AppLockController
    @AppStorage(UserDefaultsKey.appColorScheme.rawValue)
    private var storedThemeRaw = AppColorScheme.system.rawValue
}
