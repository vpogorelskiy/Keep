import Analytics
import CoreDomain
import CoreUtilities
@testable import Tags
import TagsApi

struct TestTagsDeps: RenameTagUseCaseImplDeps, DeleteTagUseCaseImplDeps {
    let tagRepository: TagRepository
    let userDefaultsStorage: UserDefaultsStorageProtocol
}

/// Deps of both Tags ViewModels, all test doubles.
struct TestTagsViewModelDeps: TagsListViewModelDeps, TagsPickerViewModelDeps {
    let observe: StubObserveTagsUseCase
    let create: SpyCreateTagUseCase
    let rename: SpyRenameTagUseCase
    let delete: SpyDeleteTagUseCase
    let recent: StubGetRecentTagsUseCase
    let analytics: any AnalyticsService

    var observeTagsUseCase: ObserveTagsUseCase { observe }
    var createTagUseCase: CreateTagUseCase { create }
    var renameTagUseCase: RenameTagUseCase { rename }
    var deleteTagUseCase: DeleteTagUseCase { delete }
    var getRecentTagsUseCase: GetRecentTagsUseCase { recent }
}

struct StubError: Error {}
