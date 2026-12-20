import CoreDomain
import TagsApi

public struct ObserveTagsUseCaseImpl: ObserveTagsUseCase {
    // MARK: - Constructors

    public init(tagRepository: TagRepository) {
        self.tagRepository = tagRepository
    }

    // MARK: - Public Methods

    public func execute() -> AsyncStream<[TagUsage]> {
        tagRepository.tagUsageUpdates()
    }

    // MARK: - Private Variables

    private let tagRepository: TagRepository
}
