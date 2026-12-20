import Accounts
import AccountsApi
import Categories
import CategoriesApi
import FactoryKit
import Favorites
import FavoritesApi
import Tags
import TagsApi
import Transactions
import TransactionsApi

private struct ContainerFavoritesViewsFactoryDeps: FavoritesViewsFactoryImplDeps {
    var getAccountsUseCase: GetAccountsUseCase { Container.shared.getAccountsUseCase() }
    var getCategoriesUseCase: GetCategoriesUseCase { Container.shared.getCategoriesUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var getRecentTagsUseCase: GetRecentTagsUseCase { Container.shared.getRecentTagsUseCase() }
    var getTagsUseCase: GetTagsUseCase { Container.shared.getTagsUseCase() }
    var tagsViewsFactory: TagsViewsFactory { Container.shared.tagsViewsFactory() }
}

extension Container {
    var favoritesViewsFactory: Factory<FavoritesViewsFactory> {
        self { FavoritesViewsFactoryImpl(deps: ContainerFavoritesViewsFactoryDeps()) }.shared
    }
}
