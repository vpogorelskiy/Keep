import CoreUtilities
import TagsApi

public struct GetRecentTagsUseCaseImpl: GetRecentTagsUseCase {
    // MARK: - Constructors

    public init(userDefaultsStorage: UserDefaultsStorageProtocol) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Public Methods

    public func execute() -> [String] {
        userDefaultsStorage.recentTags
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
}