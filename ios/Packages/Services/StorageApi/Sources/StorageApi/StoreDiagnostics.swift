#if ALLOW_IAP_BYPASS
import Foundation

/// Read-only facts about the open sync document, for developer tools.
///
/// Used by the Data Store Inspector (Settings → Developer) and compiled out of Release builds. A
/// diagnostics pass never writes and never triggers an open: the document's heads and the file's bytes
/// stay unchanged, and a closed store stays closed.
public protocol DocumentDiagnosticsProviding: AnyObject {
    /// Facts of the open document file, or `nil` while no document is open.
    ///
    /// A closed document is nothing to inspect, not an error.
    func documentDiagnostics() throws -> DocumentDiagnostics?

    /// The collection's live entity ids: the ids of every map of its root key, including ids that a
    /// concurrently-created losing map still holds. A tombstoned id is no longer a map entry.
    func liveEntityIds(collection: DocumentCollection) throws -> Set<String>

    /// The collection's tombstoned ids: deletes that win over later writes to the same id.
    func tombstoneIds(collection: DocumentCollection) throws -> Set<String>
}

/// Read-only facts about the open document file.
public struct DocumentDiagnostics: Sendable, Equatable {
    // MARK: - Public Variables

    public let fileURL: URL
    /// Bytes of the file on disk; the in-memory document can be ahead of it.
    public let fileSizeBytes: Int?
    public let formatVersion: Int64

    // MARK: - Constructors

    public init(
        fileURL: URL,
        fileSizeBytes: Int?,
        formatVersion: Int64
    ) {
        self.fileURL = fileURL
        self.fileSizeBytes = fileSizeBytes
        self.formatVersion = formatVersion
    }
}

/// Read-only facts and content checksums of the local SQLite store, for developer tools.
///
/// Used by the Data Store Inspector (Settings → Developer) and compiled out of Release builds.
/// Nothing here writes.
public protocol LocalStoreDiagnosticsProviding: AnyObject {
    /// Returns the store's file facts, per-table row counts and content checksums.
    ///
    /// - Throws: An error when the database can't be read.
    func localStoreDiagnostics() async throws -> LocalStoreDiagnostics
}

/// Read-only facts and content checksums of the local store.
public struct LocalStoreDiagnostics: Sendable, Equatable {
    // MARK: - Public Variables

    /// The store file; nil for an in-memory store (tests, previews).
    public let fileURL: URL?
    public let fileSizeBytes: Int?
    /// The write-ahead log companion of the store file; nil without a file.
    public let walFileSizeBytes: Int?
    /// Synced tables (they mirror the document and can be rebuilt), in a fixed order that also orders
    /// `contentChecksumHex`.
    public let syncedTables: [LocalTableDiagnostics]
    /// Device-only tables, in a fixed order that also orders `contentChecksumHex`.
    public let localOnlyTables: [LocalTableDiagnostics]
    /// SHA-256 over the canonical content of every table above, in order.
    public let contentChecksumHex: String

    // MARK: - Constructors

    public init(
        fileURL: URL?,
        fileSizeBytes: Int?,
        walFileSizeBytes: Int?,
        syncedTables: [LocalTableDiagnostics],
        localOnlyTables: [LocalTableDiagnostics],
        contentChecksumHex: String
    ) {
        self.fileURL = fileURL
        self.fileSizeBytes = fileSizeBytes
        self.walFileSizeBytes = walFileSizeBytes
        self.syncedTables = syncedTables
        self.localOnlyTables = localOnlyTables
        self.contentChecksumHex = contentChecksumHex
    }
}

/// One table's row count and canonical content checksum.
public struct LocalTableDiagnostics: Sendable, Equatable {
    // MARK: - Public Variables

    public let name: String
    public let rowCount: Int
    /// SHA-256 over the table's rows in canonical form: each row's columns sorted by name with
    /// length-prefixed values, the row strings sorted lexicographically. Independent of row order,
    /// rowid and page layout.
    public let contentChecksumHex: String

    // MARK: - Constructors

    public init(
        name: String,
        rowCount: Int,
        contentChecksumHex: String
    ) {
        self.name = name
        self.rowCount = rowCount
        self.contentChecksumHex = contentChecksumHex
    }
}
#endif
