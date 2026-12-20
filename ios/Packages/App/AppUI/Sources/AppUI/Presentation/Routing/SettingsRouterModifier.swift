import AboutApi
import AccountsApi
import CategoriesApi
import CoreUI
import CoreUtilities
import CurrenciesApi
import ExportApi
import FactoryKit
import RecurringApi
import SettingsApi
import SharedAccessApi
import SwiftUI
import TagsApi
import WalletPaymentsApi

struct SettingsRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>, context: SettingsViewContext) {
        _path = path
        self.context = context
    }

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: SettingsActions.self) { action in
                switch action {
                case .selectDefaultCurrency:
                    currencySelectionScreen { context.setDefaultCurrencyId($0) }
                case .exportCSV:
                    deps.exportViewsFactory.buildExportTransactionsScreen()
                case .openSharing:
                    deps.sharedAccessViewsFactory.buildSharedAccessView()
                case .importCSV:
                    deps.exportViewsFactory.buildImportTransactionsScreen()
                case .selectVoiceLanguage:
                    voiceLanguagePickerScreen()
                case .selectTheme:
                    themePickerScreen()
                case .selectUILanguage:
                    uiLanguagePickerScreen()
                case .selectAppLockDelay:
                    deps.settingsViewsFactory.buildAppLockDelayPickerView(selected: context.appLockDelay) { delay in
                        context.selectAppLockDelay(delay)
                        path.removeLastIfPresent()
                    }
                case .openAccounts:
                    accountsScreen()
                case .openCategories:
                    categoriesScreen()
                case .openCurrencies:
                    currenciesScreen()
                case .openTags:
                    deps.tagsViewsFactory.buildTagsManagementView()
                case .openRecurring:
                    recurringRulesScreen()
                case .openApplePay:
                    applePayScreen()
                case .openAbout:
                    deps.aboutViewsFactory.buildAboutView()
                        .navigationActionHandler($path)
                case .openAddTransactions:
                    deps.makeDevAddTransactionsScreen()
                case .openDocumentRecoveryTools:
                    deps.makeDevDocumentRecoveryScreen()
                case .openDataStoreInspector:
                    deps.makeDevDataStoreInspectorScreen()
                }
            }
    }

    @Binding private var path: NavigationPath
    private let context: SettingsViewContext

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}
 
private extension SettingsRouterModifier {
    /// Default-currency picker pushed inside the Settings sheet.
    func currencySelectionScreen(onSelect: @escaping (String) -> Void) -> some View {
        deps.currenciesViewsFactory.buildCurrencyPickerView(purpose: .defaultCurrency)
            .actionHandler { action in
                if let currencyAction = action as? CurrenciesActions,
                   case .selectCurrency(let currency) = currencyAction {
                    onSelect(currency.id)
                    path.removeLastIfPresent()
                }
            }
    }

    /// Accounts list pushed inside the Settings sheet; a second way in besides Home's Balance card.
    ///
    /// Add/edit push `AccountsActions`, resolved by `accountsRouter` on the sheet's root: inside a
    /// sheet the account form is pushed, not presented as another sheet.
    func accountsScreen() -> some View {
        deps.accountsViewsFactory.buildAccountsListView(mode: .management)
            .actionHandler { action in
                guard let accountsAction = action as? AccountsActions else { return }
                path.append(accountsAction)
            }
    }

    /// Categories list pushed inside the Settings sheet. Add/edit push
    /// `CategoriesDestination`s, resolved by `categoriesRouter` on the sheet's root.
    func categoriesScreen() -> some View {
        deps.categoriesViewsFactory.buildCategoriesListView()
            .actionHandler { action in
                guard let categoryAction = action as? CategoriesActions else { return }
                switch categoryAction {
                case .addCategory(let type):
                    path.append(CategoriesDestination.add(type: type))
                case .editCategory(let id):
                    path.append(CategoriesDestination.edit(id: id))
                case .selectCategory:
                    break
                }
            }
    }

    /// Recurring rules pushed inside the Settings sheet. New and Edit Recurring push
    /// `RecurringRuleDestination`s, resolved by `recurringRulesRouter` on the sheet's root.
    func recurringRulesScreen() -> some View {
        deps.recurringViewsFactory.buildRecurringRulesView()
            .actionHandler { action in
                guard let recurringAction = action as? RecurringRulesActions else { return }
                switch recurringAction {
                case .addRule:
                    path.append(RecurringRuleDestination.add)
                case .editRule(let id):
                    path.append(RecurringRuleDestination.edit(id: id))
                }
            }
    }

    /// Currencies list pushed inside the Settings sheet; selecting one pushes its details,
    /// resolved by `currenciesRouter` on the sheet's root.
    func currenciesScreen() -> some View {
        deps.currenciesViewsFactory.buildCurrenciesListView()
            .actionHandler { action in
                if let currencyAction = action as? CurrenciesActions,
                   case .selectCurrency(let currency) = currencyAction {
                    path.append(CurrenciesDestination.detail(currency: currency))
                }
            }
    }

    /// Settings › Apple Pay. Its Merchants row pushes `WalletPaymentsDestination.merchants`, resolved
    /// by `walletPaymentsRouter` on the sheet's root.
    func applePayScreen() -> some View {
        deps.walletPaymentsViewsFactory.buildApplePaySetupView()
            .actionHandler { action in
                guard let action = action as? WalletPaymentsActions, case .openMerchants = action else { return }
                path.append(WalletPaymentsDestination.merchants)
            }
    }

    func voiceLanguagePickerScreen() -> some View {
        deps.voiceInputViewsFactory.buildVoiceLanguagePickerView(
            selectedIdentifier: context.voiceRecognitionLanguageIdentifier
        ) { identifier in
            context.setVoiceRecognitionLanguage(identifier)
            path.removeLastIfPresent()
        }
    }

    func themePickerScreen() -> some View {
        deps.settingsViewsFactory.buildThemePickerView(currentTheme: context.currentTheme) { theme in
            context.selectTheme(theme)
            path.removeLastIfPresent()
        }
    }

    func uiLanguagePickerScreen() -> some View {
        deps.settingsViewsFactory.buildUILanguagePickerView(selectedIdentifier: context.currentUILanguageIdentifier) { language in
            context.selectUILanguage(language)
            path.removeLastIfPresent()
        }
    }
}
 
extension View {
    func settingsRouter(path: Binding<NavigationPath>, context: SettingsViewContext) -> some View {
        modifier(SettingsRouterModifier(path: path, context: context))
    }
}

