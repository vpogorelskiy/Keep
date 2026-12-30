import CoreDomain

/// What the Home Favorites section shows.
///
/// Up to `capacity` cells in the user's order, a New Favorite tile in the next cell while there is room, and
/// the "All favorites" header link whenever there is at least one favorite (the Favorites screen is also
/// where favorites are edited).
struct HomeFavoritesGrid: Equatable {
    // MARK: - Public Variables

    /// 3 columns × 3 rows, visible without scrolling.
    static let capacity = 9

    /// The favorites drawn as tiles, in the user's order.
    let favorites: [Favorite]
    /// A New Favorite tile after the favorites (fewer than `capacity`, at least one).
    let showsNewFavoriteTile: Bool
    /// The "All favorites" header button: the Favorites screen is also where favorites are edited.
    let showsAllFavorites: Bool
    /// No favorites: only the "Add your first favorite" row.
    let isEmpty: Bool

    // MARK: - Constructors

    /// - Parameter favorites: every favorite, already in the user's order.
    init(
        favorites: [Favorite],
        capacity: Int = Self.capacity
    ) {
        self.favorites = Array(favorites.prefix(capacity))
        isEmpty = favorites.isEmpty
        showsNewFavoriteTile = !favorites.isEmpty && favorites.count < capacity
        showsAllFavorites = !favorites.isEmpty
    }
}
