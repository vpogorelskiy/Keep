import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreUtilities
import FactoryKit
import Favorites
import FavoritesApi
import TagsApi
import TransactionsApi

extension Container {
    var favoritesViewsFactory: Factory<FavoritesViewsFactory> {
        self { FavoritesViewsFactoryImpl(deps: AndroidFavoritesViewsFactoryDeps()) }.shared
    }
}

/// What the favorite screens read from other features; iOS has Integration's `Container+Favorites`.
private struct AndroidFavoritesViewsFactoryDeps: FavoritesViewsFactoryImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var getRecentTagsUseCase: GetRecentTagsUseCase { Container.shared.getRecentTagsUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
