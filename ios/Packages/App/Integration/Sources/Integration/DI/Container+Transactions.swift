import Accounts
import AccountsApi
import AppUI
import Categories
import CategoriesApi
import Combine
import CoreUI
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Favorites
import FavoritesApi
import Help
import HelpApi
import Recurring
import RecurringApi
import Tags
import TagsApi
import Transactions
import TransactionsApi
import WalletPayments
import WalletPaymentsApi

private struct ContainerTransactionsViewsFactoryDeps: TransactionsViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var observeFavoritesUseCase: ObserveFavoritesUseCase { Container.shared.observeFavoritesUseCase() }
    var saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase {
        Container.shared.saveFavoriteFromTransactionUseCase()
    }
    var getRecentTagsUseCase: GetRecentTagsUseCase { Container.shared.getRecentTagsUseCase() }
    var recordTagUsageUseCase: RecordTagUsageUseCase { Container.shared.recordTagUsageUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
    var splitCategoryPicker: SplitCategoryPickerProviding { AppSplitCategoryPickerProvider() }
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase {
        Container.shared.saveTransactionWithRepeatUseCase()
    }
    var recurringViewsFactory: any RecurringViewsFactory { Container.shared.recurringViewsFactory() }
    var walletCardStore: any WalletCardStoring { Container.shared.walletCardStore() }
    var featureTipEvents: any FeatureTipEventReporting { Container.shared.featureTipEvents() }
}

@MainActor
private struct ContainerDraftBadgeUpdaterDeps: DraftBadgeUpdaterDeps {
    var observeDraftsUseCase: ObserveDraftsUseCase { Container.shared.observeDraftsUseCase() }
    var badgeSetter: any AppBadgeSetting { Container.shared.appBadgeSetter() }
    var appBecameActivePublisher: AnyPublisher<Void, Never> { AppLifecycleNotifications().didBecomeActive }
}

extension Container {
    /// The app icon's badge: the number of drafts (ADR 0069). Registered here: it needs UIKit's
    /// became-active notification, which Transactions' domain doesn't import. One instance, so its writes
    /// run one at a time; started from `AppLaunchTasks.run()`.
    var draftBadgeUpdater: Factory<any DraftBadgeUpdating> {
        self { MainActor.assumeIsolated { DraftBadgeUpdater(deps: ContainerDraftBadgeUpdaterDeps()) } }
            .singleton
    }

    /// UI tests get a silent one, so the simulator's icon stays as it was.
    var appBadgeSetter: Factory<any AppBadgeSetting> {
        self {
            MainActor.assumeIsolated {
                if CommandLine.arguments.contains(AppLaunchArguments.uiTesting) {
                    return SilentBadgeSetter()
                }
                return UserNotificationBadgeSetter()
            }
        }
    }

    var transactionsViewsFactory: Factory<TransactionsViewsFactory> {
        self { TransactionsViewsFactoryImpl(deps: ContainerTransactionsViewsFactoryDeps()) }.shared
    }
}
