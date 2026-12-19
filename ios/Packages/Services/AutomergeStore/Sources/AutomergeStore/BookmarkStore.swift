import CoreUtilities
import Foundation

// MARK: - Protocol

protocol BookmarkStoring {
    var hasBookmark: Bool { get }
    func resolveSharedFileURL() -> URL?
    func saveBookmark(for url: URL) throws
    func clearBookmark()
}

// MARK: - Implementation

final class BookmarkStore {

    // MARK: - Constructors

    init(userDefaultsStorage: UserDefaultsStorageProtocol = UserDefaultsStorage()) {
        self.userDefaultsStorage = userDefaultsStorage
    }

    // MARK: - Private Variables

    private let userDefaultsStorage: UserDefaultsStorageProtocol
}

// MARK: - BookmarkStoring

extension BookmarkStore: BookmarkStoring {
    var hasBookmark: Bool {
        let data: Data? = userDefaultsStorage.value(forKey: .iCloudSharingBookmark)
        return data != nil
    }

    func resolveSharedFileURL() -> URL? {
        guard let bookmarkData: Data = userDefaultsStorage.value(forKey: .iCloudSharingBookmark) else {
            return nil
        }

        var isStale = false
        let url = try? URL(
            resolvingBookmarkData: bookmarkData,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )

        guard let url else { return nil }

        if isStale {
            Logger.shared.warning("iCloud sharing bookmark is stale — refreshing")
            if let refreshed = try? url.bookmarkData(
                options: [.minimalBookmark],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            ) {
                userDefaultsStorage.set(refreshed, forKey: .iCloudSharingBookmark)
                Logger.shared.info("iCloud sharing bookmark refreshed successfully")
            } else {
                Logger.shared.error("iCloud sharing bookmark refresh failed; keeping stale data")
            }
        }

        return url
    }

    func saveBookmark(for url: URL) throws {
        let bookmark = try url.bookmarkData(
            options: [.minimalBookmark],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        userDefaultsStorage.set(bookmark, forKey: .iCloudSharingBookmark)
    }

    func clearBookmark() {
        userDefaultsStorage.remove(forKey: .iCloudSharingBookmark)
    }
}
