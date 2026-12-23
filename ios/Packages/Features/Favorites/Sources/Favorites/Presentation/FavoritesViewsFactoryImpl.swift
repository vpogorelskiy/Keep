import AccountsApi
import Analytics
import CategoriesApi
import CoreUtilities
import FactoryKit
import FavoritesApi
import Foundation
import TagsApi
import TransactionsApi
import SwiftUI

/// Services of other features the Favorites screens need; Integration supplies them.
public protocol FavoritesViewsFactoryImplDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var getRecentTagsUseCase: GetRecentTagsUseCase { get }
    var getTagsUseCase: GetTagsUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var tagsViewsFactory: TagsViewsFactory { get }
    var analytics: any AnalyticsService { get }
}

/// Supplies the view models' deps from this module's container plus the factory's deps.
private struct ContainerFavoritesViewModelDeps: FavoritesViewModelDeps, AddFavoriteViewModelDeps {
    let external: FavoritesViewsFactoryImplDeps

    var observeFavoritesUseCase: ObserveFavoritesUseCase { Container.shared.observeFavoritesUseCase() }
    var getFavoritesUseCase: GetFavoritesUseCase { Container.shared.getFavoritesUseCase() }
    var createFavoriteUseCase: CreateFavoriteUseCase { Container.shared.createFavoriteUseCase() }
    var updateFavoriteUseCase: UpdateFavoriteUseCase { Container.shared.updateFavoriteUseCase() }
    var deleteFavoriteUseCase: DeleteFavoriteUseCase { Container.shared.deleteFavoriteUseCase() }
    var updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase { Container.shared.updateFavoritesOrderUseCase() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var observeAccountsUseCase: ObserveAccountsUseCase { external.observeAccountsUseCase }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { external.observeCategoriesUseCase }
    var getTransactionsUseCase: GetTransactionsUseCase { external.getTransactionsUseCase }
    var getRecentTagsUseCase: GetRecentTagsUseCase { external.getRecentTagsUseCase }
    var getTagsUseCase: GetTagsUseCase { external.getTagsUseCase }
    var analytics: any AnalyticsService { external.analytics }
}

public final class FavoritesViewsFactoryImpl: FavoritesViewsFactory {
    
    // MARK: - Constructors

    public init(deps: FavoritesViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - FavoritesViewsFactory

    public func buildFavoritesListView() -> AnyView {
        MainActor.assumeIsolated {
            AnyView(FavoritesScreen(viewModel: FavoritesViewModel(deps: viewModelDeps)))
        }
    }

    public func buildHomeFavoritesView() -> AnyView {
        MainActor.assumeIsolated {
            AnyView(HomeFavoritesSection(viewModel: FavoritesViewModel(deps: viewModelDeps)))
        }
    }

    public func buildAddFavoriteView() -> FavoriteFormViewResult {
        formView(mode: .create(prefill: AddFavoritePrefill()))
    }

    public func buildAddFavoriteView(prefill: AddFavoritePrefill) -> FavoriteFormViewResult {
        formView(mode: .create(prefill: prefill))
    }

    public func buildAddFavoriteView(transactionId: String) -> FavoriteFormViewResult {
        formView(mode: .createFromTransaction(id: transactionId))
    }

    public func buildEditFavoriteView(favoriteId: String) -> FavoriteFormViewResult {
        formView(mode: .edit(favoriteId: favoriteId))
    }

    // MARK: - Private variables
    
    private let deps: FavoritesViewsFactoryImplDeps

    private var viewModelDeps: ContainerFavoritesViewModelDeps {
        ContainerFavoritesViewModelDeps(external: deps)
    }
}

// MARK: - Private Methods

private extension FavoritesViewsFactoryImpl {
    func formView(mode: AddFavoriteViewModel.Mode) -> FavoriteFormViewResult {
        MainActor.assumeIsolated {
            let viewModel = AddFavoriteViewModel(deps: viewModelDeps, mode: mode)
            let screen = AddFavoriteScreen(viewModel: viewModel, tagsViewsFactory: deps.tagsViewsFactory)
            return FavoriteFormViewResult(view: AnyView(screen), context: viewModel)
        }
    }
}
