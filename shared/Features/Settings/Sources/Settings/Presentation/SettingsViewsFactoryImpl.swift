import AppLockApi
import CoreUtilities
import CurrenciesApi
import HelpApi
import SettingsApi
import StorageApi
import SwiftUI

public protocol SettingsViewsFactoryImplDeps: SettingsViewModelDeps {}

public final class SettingsViewsFactoryImpl: SettingsViewsFactory {
    // MARK: - Constructors

    public init(deps: SettingsViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - SettingsViewsFactory

    public func buildSettingsListView() -> SettingsViewResult {
        let viewModel = SettingsViewModel(deps: deps)
        return SettingsViewResult(view: AnyView(SettingsScreen(viewModel: viewModel)), context: viewModel)
    }

    public func buildThemePickerView(
        currentTheme: AppColorScheme,
        onSelect: @escaping (AppColorScheme) -> Void
    ) -> AnyView {
        AnyView(ThemePickerView(currentTheme: currentTheme, onSelect: onSelect))
    }

    public func buildUILanguagePickerView(
        selectedIdentifier: String?,
        onSelect: @escaping (AppLanguage) -> Void
    ) -> AnyView {
        AnyView(UILanguagePickerView(selectedIdentifier: selectedIdentifier, onSelect: onSelect))
    }

    public func buildAppLockDelayPickerView(
        selected: AppLockDelay,
        onSelect: @escaping (AppLockDelay) -> Void
    ) -> AnyView {
        AnyView(AppLockDelayPickerView(selected: selected, onSelect: onSelect))
    }

    // MARK: - Private Variables

    private let deps: SettingsViewsFactoryImplDeps
}
