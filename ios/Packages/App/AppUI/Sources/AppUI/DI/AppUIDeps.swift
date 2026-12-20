import AboutApi
import AccountsApi
import BudgetsApi
import CategoriesApi
import CurrenciesApi
import ExportApi
import FactoryKit
import FavoritesApi
import HelpApi
import IconPickerApi
import Monetization
import OverviewApi
import RecurringApi
import SettingsApi
import SharedAccessApi
import SwiftUI
import TagsApi
import TransactionsApi
import VoiceInputApi
import WalletPaymentsApi

/// Everything the shell (tabs, routers, sheets) needs from the feature implementations, which it can't see.
///
/// The composition root supplies the conformance.
public protocol AppUIDeps {
    var aboutViewsFactory: AboutViewsFactory { get }
    var accountsViewsFactory: AccountsViewsFactory { get }
    var budgetsViewsFactory: BudgetsViewsFactory { get }
    var categoriesViewsFactory: CategoriesViewsFactory { get }
    var currenciesViewsFactory: CurrenciesViewsFactory { get }
    var exportViewsFactory: ExportViewsFactory { get }
    var favoritesViewsFactory: FavoritesViewsFactory { get }
    var iconPickerViewsFactory: IconPickerViewsFactory { get }
    var overviewViewsFactory: OverviewViewsFactory { get }
    var recurringViewsFactory: RecurringViewsFactory { get }
    var settingsViewsFactory: SettingsViewsFactory { get }
    var sharedAccessViewsFactory: SharedAccessViewsFactory { get }
    var tagsViewsFactory: TagsViewsFactory { get }
    var transactionsViewsFactory: TransactionsViewsFactory { get }
    var voiceInputViewsFactory: VoiceInputViewsFactory { get }
    var walletPaymentsViewsFactory: WalletPaymentsViewsFactory { get }

    var getFavoritesUseCase: GetFavoritesUseCase { get }
    var incomingFileHandler: IncomingFileHandling { get }
    var draftNotificationRouter: DraftNotificationRouter { get }
    var supportCardViewModel: SupportCardViewModel { get }
    /// Opening voice input retires the "Hold + to speak" tip (Help, ADR 0062).
    var featureTipEvents: any FeatureTipEventReporting { get }

    /// Settings › Developer › Add Transactions.
    @MainActor
    func makeDevAddTransactionsScreen() -> AnyView

    /// Settings › Developer › Space File Recovery; empty in builds without developer tools.
    @MainActor
    func makeDevDocumentRecoveryScreen() -> AnyView

    /// Settings › Developer › Data Store Inspector; empty in builds without developer tools.
    @MainActor
    func makeDevDataStoreInspectorScreen() -> AnyView

    /// Ends a space file problem simulated from the developer tools.
    @MainActor
    func stopDocumentFailureSimulation() async
}

public extension Container {
    /// AppUI's only key. The composition root registers it in `autoRegister()`; tests register a mock.
    var appUIDeps: Factory<any AppUIDeps> {
        self {
            fatalError("'appUIDeps' is not registered: the composition root registers it; tests and previews register a mock")
        }
        .singleton
    }
}
