import Assets
import CoreDomain
import CoreUI
import SwiftUI

/// Favorite tiles in rows of three, with the New Favorite tile after them.
struct FavoritesTileGrid<Tile: View>: View {
    // MARK: - Constructors

    /// - Parameter newFavoriteIdentifier: the New Favorite tile's UI test identifier; `nil` leaves the tile out.
    init(
        favorites: [Favorite],
        newFavoriteIdentifier: String?,
        onAdd: @escaping () -> Void,
        @ViewBuilder tile: @escaping (Favorite) -> Tile
    ) {
        cells = favorites.map(FavoritesTileCell.favorite) + (newFavoriteIdentifier.map { [.newFavorite(identifier: $0)] } ?? [])
        self.onAdd = onAdd
        self.tile = tile
    }

    // MARK: - UI Structure

    var body: some View {
        ColumnGrid(cells, columns: FavoritesViewModel.gridColumns, spacing: Spacing.sm) { cell in
            switch cell {
            case let .favorite(favorite):
                tile(favorite)
            case let .newFavorite(identifier):
                FavoriteTile(addTitle: Strings.Common.newFavorite, action: onAdd)
                    .accessibilityIdentifier(identifier)
            }
        }
    }

    // MARK: - Private Variables

    private let cells: [FavoritesTileCell]
    private let onAdd: () -> Void
    private let tile: (Favorite) -> Tile
}

private enum FavoritesTileCell: Identifiable {
    case favorite(Favorite)
    case newFavorite(identifier: String)

    // MARK: - Public Variables

    var id: String {
        switch self {
        case let .favorite(favorite): favorite.id
        case let .newFavorite(identifier): identifier
        }
    }
}
