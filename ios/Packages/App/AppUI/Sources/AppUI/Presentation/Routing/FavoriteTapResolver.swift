import Analytics
import CoreDomain
import CoreUtilities
import FavoritesApi
import Foundation

/// What resolving a tapped favorite needs.
protocol FavoriteTapResolverDeps {
    var getFavoritesUseCase: GetFavoritesUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// Turns a tapped favorite into the transaction form's prefill (`FavoritesRouterModifier`). Kept out of
/// the modifier so its failure paths are unit-tested.
struct FavoriteTapResolver {
    typealias Deps = FavoriteTapResolverDeps

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// The prefill for `favoriteId`, or nil when it can't be used.
    ///
    /// The favorite is gone (deleted meanwhile, a normal race; logged at info) or the store read failed
    /// (logged and tracked). The router shows the "couldn't open" toast for nil.
    func prefill(favoriteId: String) async -> AddTransactionPrefill? {
        do {
            let favorites = try await deps.getFavoritesUseCase.execute()
            guard let favorite = favorites.first(where: { $0.id == favoriteId }) else {
                Logger.shared.info("Favorite tap: favorite \(favoriteId) not found (deleted meanwhile)")
                return nil
            }
            return AddTransactionPrefill(favorite: favorite)
        } catch {
            Logger.shared.error("Favorite tap: failed to load favorites: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .read)
            return nil
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}
