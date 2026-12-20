import About
import AboutApi
import AccountsApi
import AppUI
import BudgetsApi
import Categories
import CategoriesApi
import CurrenciesApi
import DevTools
import ExportApi
import FactoryKit
import Favorites
import FavoritesApi
import Help
import HelpApi
import IconPicker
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

/// What the shell sees of the feature implementations (`AppUIDeps`).
struct ContainerAppUIDeps: AppUIDeps {
    // MARK: - Public Variables

    var aboutViewsFactory: AboutViewsFactory { Container.shared.aboutViewsFactory() }
    var accountsViewsFactory: AccountsViewsFactory { Container.shared.accountsViewsFactory() }
    var budgetsViewsFactory: BudgetsViewsFactory { Container.shared.budgetsViewsFactory() }
    var categoriesViewsFactory: CategoriesViewsFactory { Container.shared.categoriesViewsFactory() }
    var currenciesViewsFactory: CurrenciesViewsFactory { Container.shared.currenciesViewsFactory() }
    var exportViewsFactory: ExportViewsFactory { Container.shared.exportViewsFactory() }
    var favoritesViewsFactory: FavoritesViewsFactory { Container.shared.favoritesViewsFactory() }
    var iconPickerViewsFactory: IconPickerViewsFactory { Container.shared.iconPickerViewsFactory() }
    var overviewViewsFactory: OverviewViewsFactory { Container.shared.overviewViewsFactory() }
    var recurringViewsFactory: RecurringViewsFactory { Container.shared.recurringViewsFactory() }
    var settingsViewsFactory: SettingsViewsFactory { Container.shared.settingsViewsFactory() }
    var sharedAccessViewsFactory: SharedAccessViewsFactory { Container.shared.sharedAccessViewsFactory() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
    var transactionsViewsFactory: TransactionsViewsFactory { Container.shared.transactionsViewsFactory() }
    var voiceInputViewsFactory: VoiceInputViewsFactory { Container.shared.voiceInputViewsFactory() }
    var walletPaymentsViewsFactory: WalletPaymentsViewsFactory { Container.shared.walletPaymentsViewsFactory() }

    var getFavoritesUseCase: GetFavoritesUseCase { Container.shared.getFavoritesUseCase() }
    var incomingFileHandler: IncomingFileHandling { Container.shared.incomingFileHandler() }
    var draftNotificationRouter: DraftNotificationRouter { Container.shared.draftNotificationRouter() }
    var supportCardViewModel: SupportCardViewModel { Container.shared.supportCardViewModel() }
    var featureTipEvents: any FeatureTipEventReporting { Container.shared.featureTipEvents() }

    // MARK: - Public Methods

    @MainActor
    func makeDevAddTransactionsScreen() -> AnyView {
        DevToolsEntryPoints.makeAddTransactionsScreen()
    }

    @MainActor
    func makeDevDocumentRecoveryScreen() -> AnyView {
        DevToolsEntryPoints.makeDocumentRecoveryScreen()
    }

    @MainActor
    func makeDevDataStoreInspectorScreen() -> AnyView {
        DevToolsEntryPoints.makeDataStoreInspectorScreen()
    }

    @MainActor
    func stopDocumentFailureSimulation() async {
        await DevToolsEntryPoints.stopDocumentFailureSimulation()
    }
}
