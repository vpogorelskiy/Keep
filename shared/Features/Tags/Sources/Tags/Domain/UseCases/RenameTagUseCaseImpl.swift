import CoreDomain
import CoreUtilities
import TagsApi

public protocol RenameTagUseCaseImplDeps {
    var tagRepository: TagRepository { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
}

/// Renames a tag in one store write (transactions, favorites, drafts, recurring rules, unused tags)
/// and the document change (`TagRepository.renameTag`), then in the recent tags. Recent tags live in
/// UserDefaults, so they change only once the store write has succeeded.
///
/// Tags are never merged: a name another tag already has is refused before anything is
/// written. The repository still merges if such a tag arrives by sync between this check and the write.
public struct RenameTagUseCaseImpl: RenameTagUseCase {
    public typealias Deps = RenameTagUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(
        tag: String,
        to newName: String
    ) async throws {
        guard let normalized = TagName.normalized(newName) else { throw TagNameError.empty }
        guard normalized != tag else { return }
        let existing = try await deps.tagRepository.tagUsage()
        guard !existing.contains(where: { $0.name == normalized }) else { throw TagNameError.alreadyExists }
        try await deps.tagRepository.renameTag(tag, to: normalized)
        RecentTagsList(userDefaultsStorage: deps.userDefaultsStorage).rename(tag, to: normalized)
    }

    // MARK: - Private Variables

    private let deps: Deps
}
