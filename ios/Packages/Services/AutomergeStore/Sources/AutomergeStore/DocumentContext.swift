import Automerge
import Foundation

/// The complete in-memory state of the active Automerge document.
///
/// Only ``AutomergeStoreImpl`` owns a live `DocumentContext` at any given time. Services that open or
/// switch documents receive a context as input and return a replacement; they never cache one between
/// calls. That keeps a single source of truth for the document.
struct DocumentContext {

    // MARK: - Internal State

    let keepDocument: KeepDocument
    let automergeDoc: Document
    let fileURL: URL
    /// Security-scoped access to a shared file, held for as long as the document is in use.
    var scopedAccess: SecurityScopedAccess? = nil
}
