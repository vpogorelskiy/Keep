import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import Currencies
import CurrenciesApi
import FactoryKit
import Favorites
import FavoritesApi
import HelpApi
import Recurring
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

    var featureTipEvents: Factory<any FeatureTipEventReporting> {
        self { MainActor.assumeIsolated { AndroidFeatureTipEvents() } }.singleton
    }

    var walletCardStore: Factory<any WalletCardStoring> {
        self { AndroidWalletCardStore() }.singleton
    }
}

// MARK: - Deps

private struct AndroidAccountsViewsFactoryDeps: AccountsViewsFactoryImplDeps {
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { Container.shared.observeCurrenciesUseCase() }
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

private struct AndroidTagsViewsFactoryDeps: TagsViewsFactoryImplDeps {
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

private struct AndroidTransactionsViewsFactoryDeps: TransactionsViewsFactoryImplDeps {
    var getCurrenciesUseCase: GetCurrenciesUseCase { Container.shared.getCurrenciesUseCase() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase {
        Container.shared.saveTransactionWithRepeatUseCase()
    }
    var recurringViewsFactory: (any RecurringViewsFactory)? { Container.shared.recurringViewsFactory() }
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
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var walletCardStore: any WalletCardStoring { Container.shared.walletCardStore() }
    var featureTipEvents: any FeatureTipEventReporting { Container.shared.featureTipEvents() }
}
