import CoreDomain
import CoreUtilities
import FactoryKit
import StorageApi
import TagsApi

/// Supplies the Tags use cases' Deps from this module's container.
private struct ContainerTagsDeps:
    RenameTagUseCaseImplDeps,
    DeleteTagUseCaseImplDeps {
    var tagRepository: TagRepository { Container.shared.tagRepository() }
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
}

extension Container {
    public var getTagsUseCase: Factory<GetTagsUseCase> {
        self { GetTagsUseCaseImpl(tagRepository: self.tagRepository()) }
            .shared
    }

    public var observeTagsUseCase: Factory<ObserveTagsUseCase> {
        self { ObserveTagsUseCaseImpl(tagRepository: self.tagRepository()) }
            .shared
    }

    public var renameTagUseCase: Factory<RenameTagUseCase> {
        self { RenameTagUseCaseImpl(deps: ContainerTagsDeps()) }
            .shared
    }

    public var deleteTagUseCase: Factory<DeleteTagUseCase> {
        self { DeleteTagUseCaseImpl(deps: ContainerTagsDeps()) }
            .shared
    }

    public var createTagUseCase: Factory<CreateTagUseCase> {
        self { CreateTagUseCaseImpl(tagRepository: self.tagRepository()) }
            .shared
    }

    public var getRecentTagsUseCase: Factory<GetRecentTagsUseCase> {
        self { GetRecentTagsUseCaseImpl(userDefaultsStorage: self.userDefaultsStorage()) }
            .shared
    }

    public var recordTagUsageUseCase: Factory<RecordTagUsageUseCase> {
        self { RecordTagUsageUseCaseImpl(userDefaultsStorage: self.userDefaultsStorage()) }
            .shared
    }
}
