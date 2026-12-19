import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// The local query store: an SQLite database that mirrors the synced document and keeps the
/// device-only data (favorites, drafts, unused tags).
///
/// The document stays the source of truth for synced entities (ADR 0001, 0013): their tables are a
/// cache that hydration can always rebuild. A store that can't be opened or migrated is deleted and
/// created empty, and the next hydration fills it from the document.
public final class LocalStore: Sendable {
    // MARK: - Public Variables

    public static let fileName = "local-store.sqlite"

    public static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: fileName)
    }

    let writer: any DatabaseWriter

    // MARK: - Constructors

    init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    // MARK: - Public Methods

    /// Opens the store at `url`, creating it and its folder if needed, and runs pending migrations.
    ///
    /// When that fails the files are deleted and an empty store is created instead.
    public static func open(at url: URL = defaultURL) throws -> LocalStore {
        do {
            return try makePool(at: url)
        } catch {
            Logger.shared.error("[LocalStore] opening \(url.lastPathComponent) failed, starting with an empty store (rebuilt from the document): \(error)")
            removeFiles(at: url)
            return try makePool(at: url)
        }
    }

    /// An in-memory store for tests and previews, migrated like a file store.
    public static func inMemory() throws -> LocalStore {
        let queue = try DatabaseQueue(configuration: makeConfiguration())
        try LocalStoreMigrator.migrator.migrate(queue)
        return LocalStore(writer: queue)
    }

    /// Deletes the store file and its `-wal` / `-shm` companions at `url`, if present.
    public static func removeFiles(at url: URL) {
        for suffix in Constants.fileSuffixes {
            let fileURL = URL(fileURLWithPath: url.path + suffix)
            guard FileManager.default.fileExists(atPath: fileURL.path) else { continue }
            do {
                try FileManager.default.removeItem(at: fileURL)
            } catch {
                Logger.shared.error("[LocalStore] could not remove \(fileURL.lastPathComponent): \(error)")
            }
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let fileSuffixes = ["", "-wal", "-shm"]
    }
}

// MARK: - Private Methods

private extension LocalStore {
    static func makePool(at url: URL) throws -> LocalStore {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let pool = try DatabasePool(path: url.path, configuration: makeConfiguration())
        try LocalStoreMigrator.migrator.migrate(pool)
        return LocalStore(writer: pool)
    }

    static func makeConfiguration() -> Configuration {
        var configuration = Configuration()
        // Callers are user-initiated tasks. Matching the QoS avoids a priority inversion when a read
        // waits for a default-QoS reader.
        configuration.qos = .userInitiated
        configuration.prepareDatabase { db in
            // `fold(text)`: TransactionSearchText.fold, for matching account and category names.
            db.add(function: DatabaseFunction("fold", argumentCount: 1, pure: true) { values in
                String.fromDatabaseValue(values[0]).map(TransactionSearchText.fold)
            })
        }
        #if DEBUG
        configuration.publicStatementArguments = true
        #endif
        return configuration
    }
}
