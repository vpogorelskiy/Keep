import CoreDomain
import TagsApi

public struct CreateTagUseCaseImpl: CreateTagUseCase {
    // MARK: - Constructors

    public init(tagRepository: TagRepository) {
        self.tagRepository = tagRepository
    }

    // MARK: - Public Methods

    public func execute(name: String) async throws {
        try await tagRepository.addTag(name)
    }

    // MARK: - Private Variables

    private let tagRepository: TagRepository
}
