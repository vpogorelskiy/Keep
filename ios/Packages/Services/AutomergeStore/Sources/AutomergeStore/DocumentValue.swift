import Automerge
import Foundation

/// A part of the Automerge document copied into plain Swift values.
///
/// It can be reshaped and decoded without further calls into Automerge. Maps and lists hold the
/// visible (winning) value of each key or index, like `Document.get`.
indirect enum DocumentValue: Equatable {
    case scalar(ScalarValue)
    case map([String: DocumentValue])
    case list([DocumentValue])
    /// An Automerge Text object, read as its string.
    case text(String)

    // MARK: - Constructors

    /// Reads `value` from `document`, copying objects recursively with one Automerge call per object.
    init(
        _ value: Value,
        in document: Document
    ) throws {
        switch value {
        case .Scalar(let scalar):
            self = .scalar(scalar)
        case .Object(let id, .Map):
            self = .map(try Self.entries(of: id, in: document))
        case .Object(let id, .List):
            self = .list(try document.values(obj: id).map { try DocumentValue($0, in: document) })
        case .Object(let id, .Text):
            self = .text(try document.text(obj: id))
        }
    }

    // MARK: - Public Methods

    /// Returns the entries of the map `id` with their values read recursively.
    ///
    /// The entries come in the document's key order, which is sorted.
    static func orderedEntries(of id: ObjId, in document: Document) throws -> [(key: String, value: DocumentValue)] {
        try document.mapEntries(obj: id).map { key, value in (key, try DocumentValue(value, in: document)) }
    }
}

// MARK: - Private Methods

private extension DocumentValue {
    static func entries(of id: ObjId, in document: Document) throws -> [String: DocumentValue] {
        var result: [String: DocumentValue] = [:]
        for (key, value) in try orderedEntries(of: id, in: document) {
            result[key] = value
        }
        return result
    }
}
