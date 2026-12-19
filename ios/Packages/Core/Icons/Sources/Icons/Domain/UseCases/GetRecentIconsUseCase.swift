import CoreUtilities

/// Returns the icons the user picked recently.
public protocol GetRecentIconsUseCase {
    /// Returns the most recently used catalogue icon ids, most-recent first.
    func execute() -> [String]
}

/// Reads the recent icons from ``UserDefaultsStorageProtocol``.
public struct GetRecentIconsUseCaseImpl: GetRecentIconsUseCase {
    // MARK: - Constructors

    public init(userDefaultsStorage: UserDefaultsStorageProtocol) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Public Methods

    public func execute() -> [String] {
        userDefaultsStorage.recentIcons
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
}
