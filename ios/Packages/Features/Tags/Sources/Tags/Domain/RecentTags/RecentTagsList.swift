import CoreUtilities

/// Keeps the device-only recent tags (UserDefaults, most recent first).
///
/// In step with a rename or removal, so the Add Transaction chips don't offer a tag that no longer exists.
struct RecentTagsList {
    // MARK: - Constructors

    init(userDefaultsStorage: UserDefaultsStorageProtocol) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Public Methods

    /// Replaces `name` by `newName` in place; when `newName` is already listed, the earlier of the two
    /// positions is kept.
    func rename(
        _ name: String,
        to newName: String
    ) {
        let recent = userDefaultsStorage.recentTags
        guard recent.contains(name) else { return }
        var seen = Set<String>()
        save(recent.map { $0 == name ? newName : $0 }.filter { seen.insert($0).inserted })
    }

    func remove(_ name: String) {
        let recent = userDefaultsStorage.recentTags
        guard recent.contains(name) else { return }
        save(recent.filter { $0 != name })
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
}

// MARK: - Private Methods

private extension RecentTagsList {
    func save(_ tags: [String]) {
        userDefaultsStorage.set(tags, forKey: UserDefaultsKey.recentTags.rawValue)
    }
}
