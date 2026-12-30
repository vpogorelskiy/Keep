import CoreUtilities
import Foundation
import StorageApi

// MARK: - Protocol

protocol DocumentSnapshotStoring {
    func save(_ data: Data) throws
    func deleteExpired()
    func deleteAll()
}

// MARK: - Implementation

// TODO(KEEP-071): Restoring a snapshot isn't implemented yet.

/// Copies of the data taken before something replaces it.
///
/// They are kept in Application Support/Snapshots for 30 days.
struct DocumentSnapshotStore {
    // MARK: - Constructors

    init(
        directory: URL = Self.defaultDirectory,
        fileManager: FileManager = .default,
        now: @escaping () -> Date = Date.init
    ) {
        self.directory = directory
        self.fileManager = fileManager
        self.now = now
    }

    // MARK: - Private Variables

    private let directory: URL
    private let fileManager: FileManager
    private let now: () -> Date

    private static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Constants.directoryName, isDirectory: true)
    }

    private enum Constants {
        static let directoryName = "Snapshots"
        static let filePrefix = "snapshot-"
        static let lifetime: TimeInterval = 30 * 24 * 60 * 60
    }
}

// MARK: - DocumentSnapshotStoring

extension DocumentSnapshotStore: DocumentSnapshotStoring {
    func save(_ data: Data) throws {
        deleteExpired()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let date = now()
        let name = "\(Constants.filePrefix)\(Int(date.timeIntervalSince1970))-\(UUID().uuidString)"
        let url = directory
            .appendingPathComponent(name)
            .appendingPathExtension(AutomergeDocumentFileNaming.fileExtension)
        try data.write(to: url, options: .atomic)
        try fileManager.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        Logger.shared.info("Saved a snapshot of the data at \(url.lastPathComponent)")
    }

    func deleteExpired() {
        let oldestKept = now().addingTimeInterval(-Constants.lifetime)
        for url in snapshotFiles() {
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            guard let modified, modified < oldestKept else { continue }
            try? fileManager.removeItem(at: url)
        }
    }

    func deleteAll() {
        snapshotFiles().forEach { try? fileManager.removeItem(at: $0) }
    }
}

// MARK: - Private Methods

private extension DocumentSnapshotStore {
    func snapshotFiles() -> [URL] {
        let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        )
        return files ?? []
    }
}
