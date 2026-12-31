import About
import AboutApi
import Assets
import CoreUI
import CurrenciesApi
import FactoryKit
import Observation
import SettingsApi
import SharedAccess
import SharedAccessApi
import SwiftUI
import TagsApi
import VoiceInputApi

/// Settings and everything it pushes: a full screen over the tabs, with a back arrow (`design/android.md`).
///
/// It is Android's counterpart of AppUI's `SettingsSheet` and the routers around it.
struct SettingsFlow: View {
    // MARK: - UI Structure

    var body: some View {
        NavigationStack(path: $path) {
            settings.result.view
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        backButton
                    }
                }
                .navigationActionHandler($path)
                .navigationDestination(for: SettingsActions.self) { action in
                    destination(for: action)
                }
                .navigationDestination(for: Currency.self) { currency in
                    Container.shared.currenciesViewsFactory().buildCurrencyDetailsView(currency: currency)
                }
                .navigationDestination(for: AboutActions.self) { action in
                    destination(for: action)
                }
                .accountsRouter(path: $path)
                .categoriesRouter(path: $path)
                .recurringRulesRouter(path: $path)
        }
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            // Material's arrow, as on the screens pushed after this one; it isn't an SF Symbol here.
            Image(systemName: "arrow.left") // swiftlint:disable:this sf_symbol_literal
                .font(.system(size: Constants.backArrowSize))
                .foregroundStyle(AppColors.Text.primary)
        }
        .accessibilityLabel(Strings.Common.back)
    }

    // MARK: - Private Variables

    /// Built once per presentation: the content runs again on every redraw.
    @State private var settings = SettingsHolder()
    @State private var path = NavigationPath()
    @Environment(\.dismiss) private var dismiss

    // MARK: - Constants

    private enum Constants {
        static let backArrowSize: CGFloat = 24
    }
}

// MARK: - Private Methods

private extension SettingsFlow {
    @ViewBuilder
    func destination(for action: SettingsActions) -> some View {
        switch action {
        case .openAccounts:
            AccountsListScreen { path.append($0) }
                .toolbarBackground(AppColors.Background.grouped, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        case .openCategories:
            CategoriesListScreen(path: $path)
        case .openCurrencies:
            Container.shared.currenciesViewsFactory().buildCurrenciesListView()
                .actionHandler { action in
                    guard case .selectCurrency(let currency) = action as? CurrenciesActions else { return }
                    path.append(currency)
                }
        case .openTags:
            Container.shared.tagsViewsFactory().buildTagsManagementView()
        case .openRecurring:
            RecurringRulesListScreen(path: $path)
        case .selectDefaultCurrency:
            CurrencyPickerScreen(purpose: .defaultCurrency) { id in
                settings.result.context.setDefaultCurrencyId(id)
                path.removeLastIfPresent()
            }
        case .selectTheme:
            Container.shared.settingsViewsFactory()
                .buildThemePickerView(currentTheme: settings.result.context.currentTheme) { theme in
                    settings.result.context.selectTheme(theme)
                    path.removeLastIfPresent()
                }
        case .selectUILanguage:
            Container.shared.settingsViewsFactory().buildUILanguagePickerView(
                selectedIdentifier: settings.result.context.currentUILanguageIdentifier
            ) { language in
                settings.result.context.selectUILanguage(language)
                path.removeLastIfPresent()
            }
        case .selectVoiceLanguage:
            Container.shared.voiceInputViewsFactory().buildVoiceLanguagePickerView(
                selectedIdentifier: settings.result.context.voiceRecognitionLanguageIdentifier
            ) { identifier in
                settings.result.context.setVoiceRecognitionLanguage(identifier)
                path.removeLastIfPresent()
            }
        case .openSharing:
            Container.shared.sharedAccessViewsFactory().buildSharedAccessView()
        case .exportCSV:
            Container.shared.exportViewsFactory().buildExportTransactionsScreen()
        case .importCSV:
            Container.shared.exportViewsFactory().buildImportTransactionsScreen()
        case .openAbout:
            Container.shared.aboutViewsFactory().buildAboutView()
                .navigationActionHandler($path)
        case .selectAppLockDelay:
            Container.shared.settingsViewsFactory()
                .buildAppLockDelayPickerView(selected: settings.result.context.appLockDelay) { delay in
                    settings.result.context.selectAppLockDelay(delay)
                    path.removeLastIfPresent()
                }
        case .openApplePay, .openAddTransactions, .openDocumentRecoveryTools,
             .openDataStoreInspector:
            // Settings hides these rows on Android.
            EmptyView()
        }
    }

    @ViewBuilder
    func destination(for action: AboutActions) -> some View {
        switch action {
        case .openSourceLibraries:
            Container.shared.aboutViewsFactory().buildOpenSourceLibrariesView()
                .navigationActionHandler($path)
        case .license(let library):
            Container.shared.aboutViewsFactory().buildLicenseTextView(library: library)
        }
    }
}

/// Keeps the Settings list the factory built, view and context, for as long as Settings is open.
@MainActor
@Observable
private final class SettingsHolder {
    // MARK: - Public Variables

    let result = Container.shared.settingsViewsFactory().buildSettingsListView()
}
