import CoreUtilities

/// Records that the user picked an icon.
public protocol RecordIconUsageUseCase {
    /// Moves `iconId` to the front of the recently used icons. Ids outside the catalogue and the
    /// placeholder (`CatalogIconID.category`) are ignored: they weren't chosen.
    func execute(iconId: String)
}

/// Keeps the most recent icons in ``UserDefaultsStorageProtocol``.
public struct RecordIconUsageUseCaseImpl: RecordIconUsageUseCase {
    // MARK: - Constructors

    public init(
        userDefaultsStorage: UserDefaultsStorageProtocol,
        catalog: IconCatalog = .shared,
        maxCount: Int = 12
    ) {
        self.userDefaultsStorage = userDefaultsStorage
        self.catalog = catalog
        self.maxCount = maxCount
    }

    // MARK: - Public Methods

    public func execute(iconId: String) {
        guard iconId != CatalogIconID.category, catalog.contains(iconId) else { return }
        var recent = userDefaultsStorage.recentIcons
        recent.removeAll { $0 == iconId }
        recent.insert(iconId, at: 0)
        userDefaultsStorage.set(Array(recent.prefix(maxCount)), forKey: UserDefaultsKey.recentIcons.rawValue)
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
    private let catalog: IconCatalog
    private let maxCount: Int
}
