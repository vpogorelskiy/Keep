import CoreDomain
import FactoryKit
import FavoritesApi
import StorageApi

extension Container {
    
    // MARK: - Use Cases

    public var getFavoritesUseCase: Factory<GetFavoritesUseCase> {
        self { GetFavoritesUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var observeFavoritesUseCase: Factory<ObserveFavoritesUseCase> {
        self { ObserveFavoritesUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var createFavoriteUseCase: Factory<CreateFavoriteUseCase> {
        self { CreateFavoriteUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var updateFavoriteUseCase: Factory<UpdateFavoriteUseCase> {
        self { UpdateFavoriteUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var deleteFavoriteUseCase: Factory<DeleteFavoriteUseCase> {
        self { DeleteFavoriteUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var updateFavoritesOrderUseCase: Factory<UpdateFavoritesOrderUseCase> {
        self { UpdateFavoritesOrderUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }

    public var saveFavoriteFromTransactionUseCase: Factory<SaveFavoriteFromTransactionUseCase> {
        self { SaveFavoriteFromTransactionUseCaseImpl(repository: self.favoriteRepository()) }
            .shared
    }
}
