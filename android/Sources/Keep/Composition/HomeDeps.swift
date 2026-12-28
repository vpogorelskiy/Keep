import Accounts
import AccountsApi
import Analytics
import CategoriesApi
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Favorites
import FavoritesApi

/// The Favorites section's and screen's services: the real use cases, and `FeatureAdapters` for the categories.
struct AndroidFavoritesDeps: FavoritesViewModelDeps {
    let observeCategoriesUseCase: ObserveCategoriesUseCase = AndroidObserveCategoriesUseCase()

    var observeFavoritesUseCase: ObserveFavoritesUseCase { Container.shared.observeFavoritesUseCase() }
    var deleteFavoriteUseCase: DeleteFavoriteUseCase { Container.shared.deleteFavoriteUseCase() }
    var updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase { Container.shared.updateFavoritesOrderUseCase() }
    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}

/// The Balance card's services: the real use cases, and `FeatureAdapters` for the currencies.
struct AndroidAccountsDeps: AccountsViewModelDeps {
    let observeCurrenciesUseCase: ObserveCurrenciesUseCase = AndroidObserveCurrenciesUseCase()
    let getCurrenciesUseCase: GetCurrenciesUseCase = AndroidGetCurrenciesUseCase()

    var observeAccountsUseCase: ObserveAccountsUseCase { Container.shared.observeAccountsUseCase() }
    var deleteAccountUseCase: DeleteAccountUseCase { Container.shared.deleteAccountUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
}
