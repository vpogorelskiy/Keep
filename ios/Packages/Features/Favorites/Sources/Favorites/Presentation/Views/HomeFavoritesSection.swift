import Assets
import CoreDomain
import CoreUI
import FavoritesApi
import SwiftUI

/// The Favorites section of the Home tab (Penpot "Home").
///
/// Up to 9 tiles in the user's order, a New Favorite tile while there is room, "All favorites" in the header,
/// and an "Add your first favorite" row without favorites. Tiles only add transactions; editing and
/// reordering happen on the Favorites screen. Hidden until the first list arrives, so the empty row never
/// flashes.
struct HomeFavoritesSection: View {
    // MARK: - Constructors

    init(viewModel: FavoritesViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        content
            // Runs while the section is still empty: the zero-height placeholder keeps it on screen.
            .task {
                viewModel.start()
            }
    }

    @ViewBuilder private var content: some View {
        if viewModel.isLoading {
            Color.clear
                .frame(height: 0)
        } else {
            let grid = viewModel.homeGrid
            VStack(alignment: .leading, spacing: Spacing.xs) {
                header(grid)
                if grid.isEmpty {
                    addFirstFavoriteRow
                } else {
                    tiles(grid)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Home.favoritesSection)
        }
    }

    private var addFirstFavoriteRow: some View {
        AddRow(Strings.Favorites.addFirstFavorite, action: addFavorite)
            .cardBackground()
            .accessibilityIdentifier(UITestIdentifiers.Home.addFirstFavorite)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: FavoritesViewModel
    @Environment(\.actionHandler)
    private var actionHandler
}

// MARK: - Private Methods

private extension HomeFavoritesSection {
    @ViewBuilder
    func header(_ grid: HomeFavoritesGrid) -> some View {
        if grid.showsAllFavorites {
            SectionHeader(
                Strings.Favorites.title,
                action: SectionHeader.Action(
                    Strings.Favorites.allFavorites,
                    accessibilityIdentifier: UITestIdentifiers.Home.allFavoritesButton
                ) {
                    actionHandler.handle(FavoritesActions.showAllFavorites)
                }
            )
        } else {
            SectionHeader(Strings.Favorites.title)
        }
    }

    func tiles(_ grid: HomeFavoritesGrid) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Spacing.sm),
            count: FavoritesViewModel.gridColumns
        )
        return LazyVGrid(columns: columns, spacing: Spacing.sm) {
            ForEach(grid.favorites) { favorite in
                let display = viewModel.display(for: favorite)
                FavoriteGridItem(
                    display: display,
                    isEditMode: false,
                    onTap: { actionHandler.handle(FavoritesActions.tapFavorite(id: favorite.id)) },
                    // Home has no edit mode: delete and reorder are on the Favorites screen.
                    onDelete: {},
                    onMoveEarlier: {},
                    onMoveLater: {},
                    tileIdentifier: UITestIdentifiers.Home.favorite(name: display.accessibilityName)
                )
            }
            if grid.showsNewFavoriteTile {
                FavoriteTile(addTitle: Strings.Common.newFavorite, action: addFavorite)
                    .accessibilityIdentifier(UITestIdentifiers.Home.newFavorite)
            }
        }
    }

    func addFavorite() {
        actionHandler.handle(FavoritesActions.addFavorite)
    }
}
