import AppLockApi
import Combine
import CoreUtilities
import CurrenciesApi
import HelpApi
import SettingsApi
import StorageApi
import SwiftUI

public protocol SettingsViewsFactoryImplDeps {
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { get }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { get }
    var disableCloudSharingUseCase: DisableCloudSharingUseCase { get }
    var eraseDataUseCase: EraseDataUseCase { get }
    var seedDefaultDataUseCase: SeedDefaultDataUseCase { get }
    var appLockSettings: any AppLockSettingsManaging { get }
    /// How many recurring rules there are, after every change (Manage › Recurring's value). The rules
    /// belong to Transactions, which Settings can't import; Integration provides it.
    var recurringRuleCount: AnyPublisher<Int, Never> { get }
    /// How many tags there are, after every change (Manage › Tags' value). Tags belong to the Tags
    /// feature, which Settings can't import; Integration provides it.
    var tagCount: AnyPublisher<Int, Never> { get }
    /// Developer › Preview Tips: the tips show again at their next trigger (Help, ADR 0062).
    var featureTipPreviewing: any FeatureTipPreviewing { get }
}

public final class SettingsViewsFactoryImpl: SettingsViewsFactory {
    // MARK: - Constructors

    public init(deps: SettingsViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - SettingsViewsFactory

    public func buildSettingsListView() -> SettingsViewResult {
        let viewModel = SettingsViewModel(
            setDefaultCurrencyUseCase: deps.setDefaultCurrencyUseCase,
            configureCloudSharingUseCase: deps.configureCloudSharingUseCase,
            disableCloudSharingUseCase: deps.disableCloudSharingUseCase,
            eraseDataUseCase: deps.eraseDataUseCase,
            seedDefaultDataUseCase: deps.seedDefaultDataUseCase,
            appLockSettings: deps.appLockSettings,
            recurringRuleCount: deps.recurringRuleCount,
            tagCount: deps.tagCount,
            featureTipPreviewing: deps.featureTipPreviewing
        )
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
