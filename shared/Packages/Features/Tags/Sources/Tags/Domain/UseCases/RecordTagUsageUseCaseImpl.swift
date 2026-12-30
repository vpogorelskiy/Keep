import CoreDomain
import CoreUtilities
import TagsApi

public struct RecordTagUsageUseCaseImpl: RecordTagUsageUseCase {
    // MARK: - Constructors

    public init(
        userDefaultsStorage: UserDefaultsStorageProtocol,
        maxCount: Int = 20
    ) {
        self.userDefaultsStorage = userDefaultsStorage
        self.maxCount = maxCount
    }

    // MARK: - Public Methods

    public func execute(tags: [String]) {
        var recent = userDefaultsStorage.recentTags
        for tag in TagName.normalized(tags) {
            recent.removeAll { $0 == tag }
            recent.insert(tag, at: 0)
        }
        userDefaultsStorage.set(Array(recent.prefix(maxCount)), forKey: UserDefaultsKey.recentTags.rawValue)
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
    private let maxCount: Int
}