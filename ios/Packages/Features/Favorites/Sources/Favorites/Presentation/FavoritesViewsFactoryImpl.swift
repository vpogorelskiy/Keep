import AccountsApi
import CategoriesApi
import FavoritesApi
import Foundation
import TagsApi
import TransactionsApi
import SwiftUI

/// Also supplies the view models' deps: `FavoritesViewModelDeps` and `AddFavoriteViewModelDeps`.
public protocol FavoritesViewsFactoryImplDeps: FavoritesViewModelDeps, AddFavoriteViewModelDeps {
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var tagsViewsFactory: TagsViewsFactory { get }
}

public final class FavoritesViewsFactoryImpl: FavoritesViewsFactory {
    
    // MARK: - Constructors

    public init(deps: FavoritesViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - FavoritesViewsFactory

    public func buildFavoritesListView() -> AnyView {
        let viewModel = FavoritesViewModel(deps: deps)
        return AnyView(FavoritesScreen(viewModel: viewModel))
    }

    public func buildHomeFavoritesView() -> AnyView {
        let viewModel = FavoritesViewModel(deps: deps)
        return AnyView(HomeFavoritesSection(viewModel: viewModel))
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
}

// MARK: - Private Methods

private extension FavoritesViewsFactoryImpl {
    func formView(mode: AddFavoriteViewModel.Mode) -> FavoriteFormViewResult {
        let viewModel = AddFavoriteViewModel(deps: deps, mode: mode)
        let screen = AddFavoriteScreen(viewModel: viewModel, tagsViewsFactory: deps.tagsViewsFactory)
        return FavoriteFormViewResult(view: AnyView(screen), context: viewModel)
    }
}
