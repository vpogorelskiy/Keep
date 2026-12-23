import Assets
import FavoritesApi
import SwiftUI

/// Keeps the first favorite form the factory builds while its sheet is presented.
///
/// The view and the router must share one view model; the factory can run again, and `State` drops the later
/// pairs (see `AccountFormHost`).
struct FavoriteFormHost: View {
    // MARK: - Constructors

    init(
        destination: FavoritesDestination,
        path: Binding<NavigationPath>,
        favoritesViewsFactory: FavoritesViewsFactory
    ) {
        _path = path
        switch destination {
        case .add(let prefill):
            title = Strings.Common.newFavorite
            _form = State(initialValue: favoritesViewsFactory.buildAddFavoriteView(prefill: prefill ?? AddFavoritePrefill()))
        case .addFromTransaction(let id):
            title = Strings.Common.newFavorite
            _form = State(initialValue: favoritesViewsFactory.buildAddFavoriteView(transactionId: id))
        case .edit(let id):
            title = Strings.AppUI.editFavorite
            _form = State(initialValue: favoritesViewsFactory.buildEditFavoriteView(favoriteId: id))
        }
    }

    // MARK: - UI Structure

    var body: some View {
        form.view
            .navigationTitle(title)
            .favoriteFormRouter(path: $path, context: form.context)
    }

    // MARK: - Private Variables

    private let title: String
    @State private var form: FavoriteFormViewResult
    @Binding private var path: NavigationPath
}
