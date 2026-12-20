import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import FavoritesApi
import Icons
import SwiftUI

public struct FavoritesScreen: View {
    // MARK: - Constructors

    /// The screen owns its view model (`@StateObject`).
    ///
    /// It is pushed from Home, and a destination closure that runs again must not replace it (edit mode and
    /// the loaded list would reset).
    public init(viewModel: FavoritesViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                content
            }
        }
        .background(AppColors.Background.grouped.ignoresSafeArea())
        .navigationTitle(Strings.Favorites.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if viewModel.isEditMode {
                    doneButton
                } else {
                    moreMenu
                }
            }
        }
        .onChange(of: viewModel.hasFavorites) { _, hasFavorites in
            // Edit isn't offered without favorites; don't leave edit mode on behind the menu.
            if !hasFavorites {
                viewModel.isEditMode = false
            }
        }
        .task {
            viewModel.start()
        }
        .trackScreen(.favoritesList)
    }

    /// "…": the layout (a preference, rarely changed) and Edit, out of the way of the content.
    private var moreMenu: some View {
        Menu {
            Section(Strings.Favorites.viewAs) {
                layoutToggle(.grid, title: Strings.Favorites.segmentGrid, icon: Icons.Favorites.layoutGrid)
                layoutToggle(.list, title: Strings.Favorites.segmentList, icon: Icons.Favorites.layoutList)
            }
            Section {
                Button {
                    withAnimation {
                        viewModel.isEditMode = true
                    }
                } label: {
                    Label(Strings.Common.edit, systemImage: Icons.Favorites.edit)
                }
                .disabled(!viewModel.hasFavorites)
            }
        } label: {
            Image(systemName: Icons.Favorites.more)
                .foregroundStyle(AppColors.Text.primary)
        }
        .accessibilityLabel(Strings.Favorites.moreOptions)
        .accessibilityIdentifier(UITestIdentifiers.Favorites.moreButton)
    }

    /// ✓ in the accent color ends edit mode (Calm Native: confirm in modes).
    private var doneButton: some View {
        Button {
            withAnimation {
                viewModel.isEditMode = false
            }
        } label: {
            Image(systemName: Icons.Favorites.done)
                .fontWeight(.semibold)
                .foregroundStyle(AppColors.accent)
        }
        .accessibilityLabel(Strings.Common.done)
        .accessibilityIdentifier(UITestIdentifiers.Favorites.doneButton)
    }

    @ViewBuilder private var content: some View {
        switch layout {
        case .grid:
            ScrollView {
                favoritesGrid
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.md)
            }
        case .list:
            favoritesList
        }
    }

    private var favoritesGrid: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Spacing.sm),
            count: FavoritesViewModel.gridColumns
        )

        return LazyVGrid(columns: columns, spacing: Spacing.sm) {
            ForEach(Array(viewModel.favorites.enumerated()), id: \.element.id) { index, favorite in
                gridItem(for: favorite, at: index)
            }
            FavoriteTile(addTitle: Strings.Common.newFavorite, action: addFavorite)
                .accessibilityIdentifier(UITestIdentifiers.Favorites.newFavorite)
        }
    }

    private var favoritesList: some View {
        List {
            Section {
                ForEach(viewModel.favorites) { favorite in
                    FavoriteRow(display: viewModel.display(for: favorite)) {
                        handleTap(on: favorite)
                    }
                    .listRowStyle()
                }
                .onDelete { offsets in
                    offsets.map { viewModel.favorites[$0].id }.forEach(viewModel.deleteFavorite(id:))
                }
                .onMove(perform: viewModel.moveFavorites)

                AddRow(Strings.Common.newFavorite, action: addFavorite)
                    .accessibilityIdentifier(UITestIdentifiers.Favorites.newFavorite)
                    .listRowStyle()
                    .moveDisabled(true)
                    .deleteDisabled(true)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, 0, for: .scrollContent)
        .environment(\.editMode, .constant(viewModel.isEditMode ? .active : .inactive))
        .accessibilityIdentifier(UITestIdentifiers.Favorites.list)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: FavoritesViewModel
    @State private var dropTargetFavoriteId: String?
    @AppStorage(UserDefaultsKey.favoritesLayout.rawValue)
    private var layout: FavoritesLayout = .grid
    @Environment(\.actionHandler)
    private var actionHandler

    // MARK: - Constants

    private enum Constants {
        static let dropTargetOpacity: Double = 0.7
        static let dropTargetBorderWidth: CGFloat = 2
    }
}

// MARK: - Private Methods

private extension FavoritesScreen {
    /// A layout choice in the "…" menu; menus draw a checkmark on the toggle that's on.
    func layoutToggle(_ value: FavoritesLayout, title: String, icon: String) -> some View {
        Toggle(isOn: Binding(get: { layout == value }, set: { if $0 { layout = value } })) {
            Label(title, systemImage: icon)
        }
    }

    @ViewBuilder
    func gridItem(for favorite: Favorite, at index: Int) -> some View {
        let item = FavoriteGridItem(
            display: viewModel.display(for: favorite),
            isEditMode: viewModel.isEditMode,
            onTap: { handleTap(on: favorite) },
            onDelete: { viewModel.deleteFavorite(id: favorite.id) },
            onMoveEarlier: { viewModel.moveFavoriteEarlier(id: favorite.id) },
            onMoveLater: { viewModel.moveFavoriteLater(id: favorite.id) }
        )
        // `.draggable` can't be switched off, so edit mode needs its own branch: outside it, a long
        // press would lift tiles that can't be dropped anywhere.
        if viewModel.isEditMode {
            let isDropTarget = dropTargetFavoriteId == favorite.id
            item
                .opacity(isDropTarget ? Constants.dropTargetOpacity : 1)
                .overlay {
                    RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
                        .strokeBorder(isDropTarget ? AppColors.accent : .clear, lineWidth: Constants.dropTargetBorderWidth)
                }
                .draggable(favorite.id)
                .dropDestination(for: String.self) { droppedIds, _ in
                    dropTargetFavoriteId = nil
                    guard let id = droppedIds.first,
                          let sourceIndex = viewModel.favorites.firstIndex(where: { $0.id == id }),
                          sourceIndex != index else { return true }
                    viewModel.moveFavorites(from: IndexSet(integer: sourceIndex), to: index)
                    return true
                } isTargeted: { isTargeted in
                    if isTargeted {
                        dropTargetFavoriteId = favorite.id
                    } else if dropTargetFavoriteId == favorite.id {
                        dropTargetFavoriteId = nil
                    }
                }
        } else {
            item
        }
    }

    func addFavorite() {
        actionHandler.handle(FavoritesActions.addFavorite)
    }

    func handleTap(on favorite: Favorite) {
        if viewModel.isEditMode {
            actionHandler.handle(FavoritesActions.editFavorite(id: favorite.id))
        } else {
            actionHandler.handle(FavoritesActions.tapFavorite(id: favorite.id))
        }
    }
}

// MARK: - FavoritesLayout

/// The Grid / List choice, remembered in `@AppStorage`.
private enum FavoritesLayout: String {
    case grid
    case list
}

// MARK: - List row style

private extension View {
    /// Card rows on the surface color, without the list's insets and separators: rows draw their
    /// own padding, and favorite rows their own separator (`MoneyRow(showsSeparator:)`).
    func listRowStyle() -> some View {
        listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(AppColors.Background.surface)
    }
}
