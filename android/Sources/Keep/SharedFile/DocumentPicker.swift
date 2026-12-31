#if SKIP
import android.net.Uri
import android.provider.DocumentsContract
import androidx.activity.result.contract.ActivityResultContracts
import Foundation
import SwiftUI

/// Android's system pickers for documents, called from native Swift by `AndroidPlatformPresenters`.
///
/// Each call shows the picker and reports once: the document's address, or nil when the user closed the picker.
/// A result that arrives after the system ended the app is lost, and the user picks again.
public final class DocumentPicker: @unchecked Sendable {
    public init() {}

    /// Shows the picker for one existing document. Returns why it couldn't, or nil when it is showing.
    public func open(onResult: @escaping (String?) -> Void) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return Self.noActivity }
        do {
            let created = activity.activityResultRegistry.register(nextKey(), ActivityResultContracts.OpenDocument()) { uri in
                finish(uri, onResult: onResult)
            }
            unregister = { created.unregister() }
            // Providers know `.keep` files as plain bytes, each under its own type, so all files stay selectable.
            created.launch(kotlin.arrayOf("*/*"))
            return nil
        } catch {
            return failed(error)
        }
    }

    /// Shows the picker for the place and name of a new, empty document. Returns why it couldn't, or nil when it is
    /// showing.
    public func create(_ name: String, onResult: @escaping (String?) -> Void) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return Self.noActivity }
        do {
            // A provider may add the type's own extension to a name that lacks it. Only CSV's is known everywhere, so
            // other files are plain bytes.
            let type = name.lowercased().hasSuffix(".csv") ? "text/csv" : "application/octet-stream"
            let contract = ActivityResultContracts.CreateDocument(type)
            let created = activity.activityResultRegistry.register(nextKey(), contract) { uri in
                finish(uri, onResult: onResult)
            }
            unregister = { created.unregister() }
            created.launch(name)
            return nil
        } catch {
            return failed(error)
        }
    }

    /// Deletes a document `create` made. Returns why it couldn't, or nil when it is gone.
    public func delete(_ address: String) -> String? {
        do {
            let resolver = ProcessInfo.processInfo.androidContext.applicationContext.contentResolver
            return DocumentsContract.deleteDocument(resolver, Uri.parse(address)) ? nil : "The provider kept the document"
        } catch {
            return failed(error)
        }
    }

    private static let noActivity = "The app has no activity"

    private var unregister: (() -> Void)?

    private func nextKey() -> String {
        "keep.documents.\(java.util.UUID.randomUUID())"
    }

    private func finish(_ uri: Uri?, onResult: (String?) -> Void) {
        unregister?()
        unregister = nil
        onResult(uri?.toString())
    }

    private func failed(_ error: Error) -> String {
        unregister?()
        unregister = nil
        return (error as? ErrorException)?.cause?.toString() ?? "\(error)"
    }
}
#endif
