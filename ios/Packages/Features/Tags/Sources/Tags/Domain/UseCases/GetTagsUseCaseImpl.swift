import CoreDomain
import TagsApi

public struct GetTagsUseCaseImpl: GetTagsUseCase {
    // MARK: - Constructors

    public init(tagRepository: TagRepository) {
        self.tagRepository = tagRepository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [TagUsage] {
        try await tagRepository.tagUsage()
    }

    // MARK: - Private Variables

    private let tagRepository: TagRepository
}
