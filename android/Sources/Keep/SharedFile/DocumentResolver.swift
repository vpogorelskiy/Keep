#if SKIP
import android.content.Intent
import android.database.ContentObserver
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import Foundation

/// What a `DocumentResolver` call returned. `failure` is nil when it worked.
public final class DocumentResult: @unchecked Sendable {
    /// One of the `DocumentResolver.failure…` codes.
    public let failure: String?
    public let message: String
    public let contents: Data?
    public let name: String?
    /// Milliseconds since 1970, or -1 when the provider doesn't say.
    public let modified: Int64
    /// Bytes, or -1 when the provider doesn't say.
    public let size: Int64
    public let isWritable: Bool

    init(
        failure: String? = nil,
        message: String = "",
        contents: Data? = nil,
        name: String? = nil,
        modified: Int64 = Int64(-1),
        size: Int64 = Int64(-1),
        isWritable: Bool = false
    ) {
        self.failure = failure
        self.message = message
        self.contents = contents
        self.name = name
        self.modified = modified
        self.size = size
        self.isWritable = isWritable
    }
}

/// Android's `ContentResolver` for documents, called from native Swift by `AndroidDocumentAccess`.
///
/// Every call blocks until the other app answers. Failures come back as codes: a Kotlin exception loses its type
/// on the way to native Swift.
public final class DocumentResolver: @unchecked Sendable {
    public static let failureNotFound = "notFound"
    public static let failureAccessDenied = "accessDenied"
    public static let failureUnavailable = "unavailable"

    public init() {}

    public func metadata(_ address: String) -> DocumentResult {
        do {
            let uri = Uri.parse(address)
            let columns = [
                OpenableColumns.DISPLAY_NAME,
                OpenableColumns.SIZE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
                DocumentsContract.Document.COLUMN_FLAGS
            ]
            guard let cursor = resolver.query(uri, columns.toList().toTypedArray(), nil, nil, nil) else {
                return missingOrUnavailable(uri)
            }
            defer { cursor.close() }
            guard cursor.moveToFirst() else { return missingOrUnavailable(uri) }
            let nameColumn = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            let sizeColumn = cursor.getColumnIndex(OpenableColumns.SIZE)
            let modifiedColumn = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
            let flagsColumn = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_FLAGS)
            let flags = flagsColumn >= 0 && !cursor.isNull(flagsColumn) ? cursor.getInt(flagsColumn) : 0
            return DocumentResult(
                name: nameColumn >= 0 ? cursor.getString(nameColumn) : nil,
                modified: modifiedColumn >= 0 && !cursor.isNull(modifiedColumn) ? cursor.getLong(modifiedColumn) : Int64(-1),
                size: sizeColumn >= 0 && !cursor.isNull(sizeColumn) ? cursor.getLong(sizeColumn) : Int64(-1),
                isWritable: (flags & DocumentsContract.Document.FLAG_SUPPORTS_WRITE) != 0
            )
        } catch {
            return failed(error)
        }
    }

    public func read(_ address: String) -> DocumentResult {
        do {
            guard let stream = resolver.openInputStream(Uri.parse(address)) else {
                return DocumentResult(failure: Self.failureUnavailable, message: "The provider opened no stream")
            }
            defer { stream.close() }
            return DocumentResult(contents: Data(platformValue: stream.readBytes()))
        } catch {
            return failed(error)
        }
    }

    /// Replaces the document's contents. An interrupted write leaves the start of them.
    public func write(_ address: String, contents: Data) -> DocumentResult {
        do {
            // "wt" cuts the old contents off; plain "w" keeps their end since Android 10.
            guard let stream = resolver.openOutputStream(Uri.parse(address), "wt") else {
                return DocumentResult(failure: Self.failureUnavailable, message: "The provider opened no stream")
            }
            defer { stream.close() }
            stream.write(contents.platformValue)
            stream.flush()
            return DocumentResult()
        } catch {
            return failed(error)
        }
    }

    public func hasPersistedAccess(_ address: String) -> Bool {
        for permission in resolver.persistedUriPermissions {
            if permission.uri.toString() == address && permission.isReadPermission && permission.isWritePermission {
                return true
            }
        }
        return false
    }

    public func persistAccess(_ address: String) -> DocumentResult {
        do {
            resolver.takePersistableUriPermission(Uri.parse(address), accessFlags)
            return DocumentResult()
        } catch {
            return failed(error)
        }
    }

    public func releaseAccess(_ address: String) -> DocumentResult {
        do {
            resolver.releasePersistableUriPermission(Uri.parse(address), accessFlags)
            return DocumentResult()
        } catch {
            return failed(error)
        }
    }

    /// Calls `onChange` when the provider reports a change of the document, until `stopObserving()`.
    public func observe(_ address: String, onChange: @escaping () -> Void) -> DocumentResult {
        stopObserving()
        do {
            let created = DocumentObserver(report: onChange)
            resolver.registerContentObserver(Uri.parse(address), false, created)
            observer = created
            return DocumentResult()
        } catch {
            return failed(error)
        }
    }

    public func stopObserving() {
        if let registered = observer {
            resolver.unregisterContentObserver(registered)
        }
        observer = nil
    }

    private var observer: DocumentObserver?

    private let accessFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION

    private var resolver: android.content.ContentResolver {
        ProcessInfo.processInfo.androidContext.applicationContext.contentResolver
    }

    /// A provider that can't find a document answers a query with nothing. Opening it tells why.
    private func missingOrUnavailable(_ uri: Uri) -> DocumentResult {
        do {
            resolver.openFileDescriptor(uri, "r")?.close()
            return DocumentResult(failure: Self.failureUnavailable, message: "The provider has no metadata")
        } catch {
            return failed(error)
        }
    }

    private func failed(_ error: Error) -> DocumentResult {
        // Skip wraps a Kotlin exception in an `Error`.
        let wrapped: Throwable? = (error as? ErrorException)?.cause
        let cause: Throwable? = wrapped ?? (error as? Throwable)
        let failure: String
        if cause is java.lang.SecurityException {
            failure = Self.failureAccessDenied
        } else if cause is java.io.FileNotFoundException {
            failure = Self.failureNotFound
        } else {
            failure = Self.failureUnavailable
        }
        return DocumentResult(failure: failure, message: cause?.toString() ?? "\(error)")
    }
}

private final class DocumentObserver: ContentObserver {
    private let report: () -> Void

    init(report: @escaping () -> Void) {
        self.report = report
        super.init(Handler(Looper.getMainLooper()))
    }

    override func onChange(selfChange: Bool) {
        report()
    }
}
#endif
