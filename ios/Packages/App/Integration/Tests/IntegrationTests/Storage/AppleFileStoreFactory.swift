@testable import AppleFileStorage
@testable import AutomergeStore
import Foundation

/// Stores over real files through the Apple provider (`UIDocument`, bookmarks, iCloud's file APIs):
/// the store and AppleFileStorage tested together.
extension AutomergeStoreImpl {
    /// - Parameter fileURLOverride: the local file, also opened at launch instead of a linked one.
    static func appleFiles(
        fileURLOverride: URL? = nil,
        bookmarks: BookmarkStoring = BookmarkStore(),
        documentFileManager: DocumentFileManaging = DocumentFileManager(),
        fileAccessor: DocumentFileAccessing = DocumentFileAccessor(),
        conflictVersions: DocumentConflictVersionProviding = FileVersionConflictProvider(),
        reflectedHeadsStore: ReflectedHeadsStoring = ReflectedHeadsStore(),
        snapshotStore: DocumentSnapshotStoring = DocumentSnapshotStore(),
        automaticOpenTimeLimit: Duration = .seconds(15)
    ) -> AutomergeStoreImpl {
        AutomergeStoreImpl(
            fileProvider: AppleSpaceFileProvider(
                fileURLOverride: fileURLOverride,
                bookmarks: bookmarks,
                documentFileManager: documentFileManager,
                fileAccessor: fileAccessor,
                conflictVersions: conflictVersions
            ),
            reflectedHeadsStore: reflectedHeadsStore,
            snapshotStore: snapshotStore,
            automaticOpenTimeLimit: automaticOpenTimeLimit
        )
    }
}
