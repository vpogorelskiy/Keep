import Automerge
import Foundation
import StorageApi

/// Root-level layout of the Automerge document.
///
/// Each persisted entity type lives in a root map keyed by `String(describing: T.self)`.
/// The maps are created up front, together with the document: if two devices each created the
/// same missing collection offline, Automerge would keep only one of the two maps and silently
/// drop every entity the other device put into its map.
enum DocumentSchema {

    private enum Constants {
        static let routingGroup = "routing"
        static let placementGroup = "placement"
        static let scheduleGroup = "schedule"
        static let valueGroup = "value"
    }

    private enum Field: String {
        case type
        case fromAmount
        case toAmount
        case fromAccountId
        case toAccountId
        case tags
        case transactionsBalance
        case parentCategoryId
        case amount
        case accountId
        case frequency
        case interval
        case startDate
        case endDate
        case skippedDates
        case currencyCode
        case merchant
        case categoryId
    }

    /// Fields that must change together.
    ///
    /// They are stored in a nested map under `name`, and any change replaces the whole map. A merge
    /// therefore keeps one device's group intact instead of mixing fields from both devices, such as
    /// a transfer type from one device with an empty destination account from the other.
    struct FieldGroup {
        let name: String
        let fields: [String]
    }

    /// Placeholder decoded for a derived field, which is not stored in the document.
    enum DerivedValue {
        case scalar(ScalarValue)
    }

    /// How a collection's entities are stored, where it differs from their Codable layout.
    struct CollectionLayout {
        var groups: [FieldGroup] = []
        /// String arrays stored as a map `{element: true}`.
        ///
        /// Concurrent additions and removals of different elements all survive a merge, where a list
        /// would merge index by index. Element order isn't preserved: the arrays read back sorted.
        var setFields: Set<String> = []
        /// Fields computed from other data on each device.
        ///
        /// They aren't stored, so they can't conflict with the data they derive from. Reads return the
        /// placeholder and the local store recomputes the real value.
        var derivedFields: [String: DerivedValue] = [:]
        /// Whether the collection's root map can exist more than once.
        ///
        /// The map was added after documents existed, so two devices may each have created it offline
        /// (see ``ensureCollections(in:)``). A merge keeps both maps as conflicting values of the root
        /// key, with only one visible through `get`. Reads then look at every map, the visible one
        /// winning for an id in several, and writes go to the visible one. ``Tombstones`` works the
        /// same way.
        var mergesConflictingMaps = false

        var matchesCodableLayout: Bool { groups.isEmpty && setFields.isEmpty && derivedFields.isEmpty }
    }

    /// Returns how `collection`, a root key, is stored.
    ///
    /// Keys that aren't a `DocumentCollection` use the plain `Codable` layout.
    static func layout(for collection: String) -> CollectionLayout {
        DocumentCollection(rawValue: collection).map(layout(for:)) ?? CollectionLayout()
    }

    static func layout(for collection: DocumentCollection) -> CollectionLayout {
        switch collection {
        case .transaction:
            return CollectionLayout(
                groups: [FieldGroup(
                    name: Constants.routingGroup,
                    fields: [Field.type, .fromAmount, .toAmount, .fromAccountId, .toAccountId].map(\.rawValue)
                )],
                setFields: [Field.tags.rawValue]
            )
        case .account:
            return CollectionLayout(derivedFields: [Field.transactionsBalance.rawValue: .scalar(.Int(0))])
        case .spendingCategory:
            return CollectionLayout(groups: [FieldGroup(
                name: Constants.placementGroup,
                fields: [Field.parentCategoryId, .type].map(\.rawValue)
            )])
        case .recurringRule:
            return CollectionLayout(
                groups: [
                    FieldGroup(name: Constants.routingGroup, fields: [Field.type, .amount, .accountId].map(\.rawValue)),
                    FieldGroup(
                        name: Constants.scheduleGroup,
                        fields: [Field.frequency, .interval, .startDate, .endDate].map(\.rawValue)
                    )
                ],
                setFields: [Field.tags.rawValue, Field.skippedDates.rawValue],
                mergesConflictingMaps: true
            )
        case .budgetLine:
            return CollectionLayout(
                groups: [FieldGroup(name: Constants.valueGroup, fields: [Field.amount, .currencyCode].map(\.rawValue))],
                mergesConflictingMaps: true
            )
        case .merchantCategory:
            let value = FieldGroup(
                name: Constants.valueGroup,
                fields: [Field.merchant, .categoryId].map(\.rawValue)
            )
            return CollectionLayout(groups: [value], mergesConflictingMaps: true)
        }
    }

    /// Returns the maps entities of `collection` are read from.
    ///
    /// The visible one, where writes go, comes first. For a collection that `mergesConflictingMaps`,
    /// the maps that lost a concurrent creation follow.
    static func collectionMaps(_ collection: String, in document: Document) throws -> [ObjId] {
        guard case .Object(let visible, .Map) = try document.get(obj: .ROOT, key: collection) else { return [] }
        guard layout(for: collection).mergesConflictingMaps else { return [visible] }
        let losing = try document.getAll(obj: .ROOT, key: collection).compactMap { value -> ObjId? in
            guard case .Object(let id, .Map) = value, id != visible else { return nil }
            return id
        }
        return [visible] + losing
    }

    /// Returns the ids stored only in a map of `collection` that lost a concurrent creation.
    ///
    /// Automerge reports no patches for changes inside such a map, so a merge reports these ids as
    /// changed (see ``DocumentChangeExtractor``).
    static func idsOutsideVisibleMap(_ collection: String, in document: Document) throws -> Set<String> {
        let maps = try collectionMaps(collection, in: document)
        guard let visible = maps.first, maps.count > 1 else { return [] }
        let visibleIds = Set(document.keys(obj: visible))
        return Set(maps.dropFirst().flatMap { document.keys(obj: $0) }).subtracting(visibleIds)
    }

    /// Root key of the document's format version. Part of the file format.
    static let formatVersionKey = "formatVersion"

    /// Root collections this app no longer has.
    ///
    /// Older files, and older builds that create the map when it is missing, still carry them. Readers
    /// ignore them and nothing writes to them (ADR 0047).
    static let retiredCollectionKeys: Set<String> = ["Project"]

    /// The newest format version this app reads. Documents without the key are version 1.
    static let currentFormatVersion: Int64 = 1

    /// A new document with every collection map already created and its format version set.
    static func makeEmptyDocument() -> Document {
        let document = Document()
        try? ensureCollections(in: document)
        try? document.put(obj: .ROOT, key: formatVersionKey, value: .Int(currentFormatVersion))
        return document
    }

    /// Returns the format version `document` was written in, or 1 when it has none.
    static func formatVersion(of document: Document) -> Int64 {
        switch try? document.get(obj: .ROOT, key: formatVersionKey) {
        case .Scalar(.Int(let version))?:
            return version
        case .Scalar(.Uint(let version))?:
            return Int64(clamping: version)
        default:
            return 1
        }
    }

    /// Creates the collection maps missing from `document`.
    ///
    /// - Returns: `true` when it changed anything.
    @discardableResult
    static func ensureCollections(in document: Document) throws -> Bool {
        var changed = false
        for name in DocumentCollection.allCases.map(\.rawValue) + [Tombstones.mapKey] {
            if case .Object(_, .Map) = try document.get(obj: .ROOT, key: name) {
                continue
            }
            _ = try document.putObject(obj: .ROOT, key: name, ty: .Map)
            changed = true
        }
        return changed
    }
}
