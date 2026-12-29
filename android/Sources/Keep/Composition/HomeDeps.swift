import Accounts
import AccountsApi
import Analytics
import Categories
import CategoriesApi
import CoreUtilities
import FactoryKit
import Favorites
import FavoritesApi

/// The Favorites section's and screen's services: the use cases of their packages.
struct AndroidFavoritesDeps: FavoritesViewModelDeps {
    var observeCategoriesUseCase: ObserveCategoriesUseCase { Container.shared.observeCategoriesUseCase() }
    var observeFavoritesUseCase: ObserveFavoritesUseCase { Container.shared.observeFavoritesUseCase() }
    var deleteFavoriteUseCase: DeleteFavoriteUseCase { Container.shared.deleteFavoriteUseCase() }
    var updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase { Container.shared.updateFavoritesOrderUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
