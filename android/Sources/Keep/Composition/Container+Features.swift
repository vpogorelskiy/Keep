import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CurrenciesApi
import FactoryKit
import Favorites
import FavoritesApi
import HelpApi
import RecurringApi
import Tags
import TagsApi
import Transactions
import TransactionsApi
import WalletPaymentsApi

// Screens' wiring of Android's composition root (ADR 0084); iOS has Integration's `Container+<Feature>` files.
// Services of features that aren't on Android yet come from `FeatureAdapters`.
extension Container {
    var accountsViewsFactory: Factory<AccountsViewsFactory> {
        self { AccountsViewsFactoryImpl(deps: AndroidAccountsViewsFactoryDeps()) }.shared
    }

    var tagsViewsFactory: Factory<TagsViewsFactory> {
        self { TagsViewsFactoryImpl(deps: AndroidTagsViewsFactoryDeps()) }.shared
    }

    var transactionsViewsFactory: Factory<TransactionsViewsFactory> {
        self { TransactionsViewsFactoryImpl(deps: AndroidTransactionsViewsFactoryDeps()) }.shared
    }

    var recurringOccurrences: Factory<any RecurringOccurrencesRunning> {
        self { MainActor.assumeIsolated { AndroidRecurringOccurrences() } }.singleton
    }

    var featureTipEvents: Factory<any FeatureTipEventReporting> {
        self { MainActor.assumeIsolated { AndroidFeatureTipEvents() } }.singleton
    }

    var walletCardStore: Factory<any WalletCardStoring> {
        self { AndroidWalletCardStore() }.singleton
    }
}

// MARK: - Deps

private struct AndroidAccountsViewsFactoryDeps: AccountsViewsFactoryImplDeps {
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase = AndroidObserveCurrenciesUseCase()
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

private struct AndroidTagsViewsFactoryDeps: TagsViewsFactoryImplDeps {
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

private struct AndroidTransactionsViewsFactoryDeps: TransactionsViewsFactoryImplDeps {
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()
    let getRecurringRulesUseCase: GetRecurringRulesUseCase = AndroidGetRecurringRulesUseCase()
    let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase = AndroidSaveTransactionWithRepeatUseCase()
    /// No Repeat in the form until the Recurring screens are on Android.
    let recurringViewsFactory: (any RecurringViewsFactory)? = nil

    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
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
    var splitCategoryPicker: SplitCategoryPickerProviding { AndroidSplitCategoryPicker() }
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrences() }
    var walletCardStore: any WalletCardStoring { Container.shared.walletCardStore() }
    var featureTipEvents: any FeatureTipEventReporting { Container.shared.featureTipEvents() }
}
