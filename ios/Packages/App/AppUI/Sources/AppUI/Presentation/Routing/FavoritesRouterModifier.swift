import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import FavoritesApi
import SwiftUI
import TransactionsApi

/// Routes `FavoritesActions`: tapping a favorite opens the transaction form prefilled from it, the favorite forms open as sheets, and "All favorites" (Home).
///
/// Appends `FavoritesPushDestination`, which `favoritesPushRouter` resolves on the stack root.
struct FavoritesRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .actionHandler(handle)
    }

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
    @Environment(\.sheetPresenter)
    private var sheetPresenter: SheetPresenter
    @Environment(\.toastPresenter)
    private var toastPresenter: ToastPresenter
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
}

/// The resolver's deps, from the modifier's injected use case and environment analytics.
private struct TapDeps: FavoriteTapResolverDeps {
    let getFavoritesUseCase: GetFavoritesUseCase
    let analytics: any AnalyticsService
}

private extension FavoritesRouterModifier {
    func handle(_ action: any ViewAction) {
        guard let favAction = action as? FavoritesActions else { return }

        switch favAction {
        case .addTransaction:
            sheetPresenter(.transaction(destination: .add(prefill: nil)))
        case .addFavorite:
            sheetPresenter(.favorite(destination: .add(prefill: nil)))

        case .tapFavorite(let id):
            Task {
                await openTransactionForm(favoriteId: id)
            }

        case .editFavorite(let id):
            sheetPresenter(.favorite(destination: .edit(id: id)))

        case .showAllFavorites:
            path.append(FavoritesPushDestination.allFavorites)
        }
    }

    /// Opens the transaction form prefilled from the favorite; a favorite that can't be used (see
    /// `FavoriteTapResolver`) shows the "couldn't open" toast instead of doing nothing.
    @MainActor
    func openTransactionForm(favoriteId: String) async {
        let resolver = FavoriteTapResolver(deps: TapDeps(getFavoritesUseCase: deps.getFavoritesUseCase, analytics: analytics))
        guard let prefill = await resolver.prefill(favoriteId: favoriteId) else {
            toastPresenter(Toast(message: Strings.Common.transactionOpenFailed, systemImage: Icons.Transactions.loadFailed))
            return
        }
        sheetPresenter(.transaction(destination: .add(prefill: prefill)))
    }
}

/// Resolves `FavoritesPushDestination` (Home › All favorites). Registered on the stack root rather than
/// on the Favorites section inside Home's scroll view; the pushed screen gets `favoritesRouter` itself,
/// since a pushed view doesn't inherit the section's handler (navigation.md).
struct FavoritesPushRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: FavoritesPushDestination.self) { destination in
                switch destination {
                case .allFavorites:
                    deps.favoritesViewsFactory.buildFavoritesListView()
                        .favoritesRouter(path: $path)
                }
            }
    }

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

extension View {
    func favoritesRouter(path: Binding<NavigationPath>) -> some View {
        modifier(FavoritesRouterModifier(path: path))
    }

    func favoritesPushRouter(path: Binding<NavigationPath>) -> some View {
        modifier(FavoritesPushRouterModifier(path: path))
    }
}
