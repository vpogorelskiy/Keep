import AccountsApi
import CategoriesApi
@testable import Favorites

/// `FavoritesViewModelDeps` backed by the test's observe-use-case mocks.
struct FavoritesViewModelTestDeps: FavoritesViewModelDeps {
    // MARK: - Public Variables

    let observeAccountsUseCase: ObserveAccountsUseCase
    let observeCategoriesUseCase: ObserveCategoriesUseCase
}
