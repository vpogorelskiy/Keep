import CoreDomain
import CoreUtilities
import TagsApi

public protocol DeleteTagUseCaseImplDeps {
    var tagRepository: TagRepository { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
}

/// Removes a tag in one store write (transactions, favorites, drafts, recurring rules, unused tags).
///
/// And the document change (`TagRepository.removeTag`), then from the recent tags once that has succeeded.
public struct DeleteTagUseCaseImpl: DeleteTagUseCase {
    public typealias Deps = DeleteTagUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(tag: String) async throws {
        try await deps.tagRepository.removeTag(tag)
        RecentTagsList(userDefaultsStorage: deps.userDefaultsStorage).remove(tag)
    }

    // MARK: - Private Variables

    private let deps: Deps
}
