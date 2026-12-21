#if ALLOW_IAP_BYPASS
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Foundation
import GRDB
import StorageApi

// MARK: - LocalStoreDiagnosticsProviding

extension LocalStore: LocalStoreDiagnosticsProviding {
    public func localStoreDiagnostics() async throws -> LocalStoreDiagnostics {
        try await writer.read { db in
            let syncedTables = try Constants.syncedTables.map { try tableDiagnostics(db, name: $0) }
            let localOnlyTables = try Constants.localOnlyTables.map { try tableDiagnostics(db, name: $0) }
            return LocalStoreDiagnostics(
                fileURL: fileURL,
                fileSizeBytes: fileSize(ofFileAt: fileURL),
                walFileSizeBytes: fileSize(ofFileAt: walFileURL),
                syncedTables: syncedTables,
                localOnlyTables: localOnlyTables,
                contentChecksumHex: totalChecksum(syncedTables: syncedTables, localOnlyTables: localOnlyTables)
            )
        }
    }
}

// MARK: - Private Methods

private extension LocalStore {
    /// The store's file, nil for an in-memory store (GRDB reports it as the path `":memory:"`).
    var fileURL: URL? {
        let path = writer.path
        guard !path.isEmpty, path != Constants.inMemoryPath else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// The store's write-ahead log companion, nil for an in-memory store.
    var walFileURL: URL? {
        fileURL.map { URL(fileURLWithPath: $0.path + Constants.walSuffix) }
    }

    func fileSize(ofFileAt url: URL?) -> Int? {
        guard let url else { return nil }
        // A nil size (unreadable or missing file) is itself the diagnostic the inspector shows.
        return (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int
    }

    /// One table's row count and content checksum. `SELECT *` never returns the implicit rowid, so
    /// the checksum stays independent of it. The name is quoted: `transaction` is an SQL keyword.
    func tableDiagnostics(_ db: Database, name: String) throws -> LocalTableDiagnostics {
        let canonicalRows = try Row.fetchAll(db, sql: "SELECT * FROM \"\(name)\"")
            .map(canonicalRowString)
            .sorted()
        var hasher = SHA256()
        hasher.update(data: Data(name.utf8))
        hasher.update(data: Data("\(canonicalRows.count)".utf8))
        for row in canonicalRows {
            hasher.update(data: Data(row.utf8))
        }
        return LocalTableDiagnostics(
            name: name,
            rowCount: canonicalRows.count,
            contentChecksumHex: Self.hex(of: hasher.finalize())
        )
    }

    /// The row in canonical form: columns sorted by name, each value length-prefixed so no content can
    /// imitate the framing separators. Equal rows always produce an equal string.
    func canonicalRowString(_ row: Row) -> String {
        let fields = row.columnNames.sorted().map { column -> String in
            let value: DatabaseValue = row[column]
            return column + Constants.fieldSeparator + canonicalValue(value)
        }
        return fields.joined(separator: Constants.rowSeparator)
    }

    func canonicalValue(_ value: DatabaseValue) -> String {
        switch value.storage {
        case .null: return "null"
        case .int64(let int): return "i\(int)"
        case .double(let double): return "d\(double)"
        case .string(let string): return "t\(string.utf8.count)" + Constants.fieldSeparator + string
        // Base64 can't contain the framing separators, so it needs no length prefix.
        case .blob(let data): return "b" + data.base64EncodedString()
        }
    }

    /// Over every table's name, row count and checksum, the tables in the fixed order of
    /// `LocalStoreDiagnostics.syncedTables` then `localOnlyTables`.
    func totalChecksum(
        syncedTables: [LocalTableDiagnostics],
        localOnlyTables: [LocalTableDiagnostics]
    ) -> String {
        var hasher = SHA256()
        for table in syncedTables + localOnlyTables {
            hasher.update(data: Data(table.name.utf8))
            hasher.update(data: Data("\(table.rowCount)".utf8))
            hasher.update(data: Data(table.contentChecksumHex.utf8))
        }
        return Self.hex(of: hasher.finalize())
    }

    static func hex(of digest: SHA256Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}

private enum Constants {
    /// Synced tables of `LocalStoreMigrator`'s schema (see the package README → Tables). The order is
    /// part of the total checksum.
    static let syncedTables = [
        "transaction", "transaction_tag", "account", "category",
        "recurring_rule", "budget_line", "merchant_category"
    ]
    /// Device-only tables; their order is part of the total checksum too.
    static let localOnlyTables = [
        "favorite", "tag", "draft", "recurring_rule_local", "recurring_reminder"
    ]
    /// Framing of a canonical row. Unit separators, one byte each: they can't appear inside a
    /// length-prefixed value's header, and content between separators is length-delimited.
    static let fieldSeparator = "\u{1f}"
    static let rowSeparator = "\u{1e}"
    static let walSuffix = "-wal"
    static let inMemoryPath = ":memory:"
}
#endif
