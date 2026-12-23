import AccountsApi
import Analytics
import CategoriesApi
@testable import Favorites
import FavoritesApi

/// `FavoritesViewModelDeps` backed by the test's mocks.
struct FavoritesViewModelTestDeps: FavoritesViewModelDeps {
    // MARK: - Public Variables

    let observeFavoritesUseCase: ObserveFavoritesUseCase
    let deleteFavoriteUseCase: DeleteFavoriteUseCase
    let updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase
    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
    var analytics: any AnalyticsService = SpyAnalyticsService()
}
