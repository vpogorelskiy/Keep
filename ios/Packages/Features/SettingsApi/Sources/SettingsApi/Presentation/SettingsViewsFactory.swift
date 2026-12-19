import AppLockApi
import CoreUtilities
import SwiftUI

import Foundation

/// Context for wiring default-currency selection when the settings screen is shown by a router.
public protocol SettingsViewContext: AnyObject {
    func setDefaultCurrencyId(_ id: String)
    var cloudSharingStatus: CloudSharingStatus { get }

    /// BCP-47 identifier of the stored voice recognition language, or `nil` for "Default".
    var voiceRecognitionLanguageIdentifier: String? { get }

    /// Persists the chosen voice recognition language identifier (or `nil` to reset to Default).
    func setVoiceRecognitionLanguage(_ identifier: String?)

    /// The currently selected app-wide theme.
    var currentTheme: AppColorScheme { get }

    /// Persists the selected app-wide theme.
    func selectTheme(_ theme: AppColorScheme)

    /// BCP-47 identifier of the stored UI language, or `nil` for "follow device language".
    var currentUILanguageIdentifier: String? { get }

    /// Persists the chosen UI language (writes to `AppleLanguages`) and signals that a restart is required.
    func selectUILanguage(_ language: AppLanguage)

    /// How long the app may stay in the background before App lock asks again.
    var appLockDelay: AppLockDelay { get }

    /// Persists the App lock delay.
    @MainActor
    func selectAppLockDelay(_ delay: AppLockDelay)
}

/// Result of building the settings list view; carries the view and context for selection callbacks.
public struct SettingsViewResult {
    public let view: AnyView
    public let context: SettingsViewContext

    public init(view: AnyView, context: SettingsViewContext) {
        self.view = view
        self.context = context
    }
}

/// Factory for building Settings feature views. Used by routers to obtain view instances while keeping action handling in the router.
@MainActor
public protocol SettingsViewsFactory {
    /// Builds the main settings screen.
    func buildSettingsListView() -> SettingsViewResult

    /// Settings › Theme.
    func buildThemePickerView(
        currentTheme: AppColorScheme,
        onSelect: @escaping (AppColorScheme) -> Void
    ) -> AnyView

    /// Settings › Language. `selectedIdentifier` is nil when the app follows the device language.
    func buildUILanguagePickerView(
        selectedIdentifier: String?,
        onSelect: @escaping (AppLanguage) -> Void
    ) -> AnyView

    /// Settings › Privacy › Require.
    func buildAppLockDelayPickerView(
        selected: AppLockDelay,
        onSelect: @escaping (AppLockDelay) -> Void
    ) -> AnyView
}
