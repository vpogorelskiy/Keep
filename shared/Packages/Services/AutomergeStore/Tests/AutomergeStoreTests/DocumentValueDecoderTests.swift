import Automerge
@testable import AutomergeStore
import CoreDomain
import Foundation
import XCTest

/// `DocumentValueDecoder` must convert stored values exactly as automerge-swift's `AutomergeDecoder`
/// does: each stored value is decoded as each of the types below, through a keyed, optional,
/// single-value and unkeyed container and as an array, by both decoders, and the outcomes must match.
/// Unsigned types skip negative values, where `AutomergeDecoder` traps.
final class DocumentValueDecoderTests: XCTestCase {
    func testConversionRules_MatchAutomergeDecoder() throws {
        for stored in Constants.storedValues {
            let document = Document()
            try stored.put(into: document, key: Constants.key)
            let snapshot = try DocumentValue(.Object(ObjId.ROOT, .Map), in: document)
            let check = OutcomeCheck(document: document, snapshot: snapshot, label: "\(stored)")

            check.allContainers(Bool.self)
            check.allContainers(String.self)
            check.allContainers(Double.self)
            check.allContainers(Float.self)
            check.allContainers(Int.self)
            check.allContainers(Int8.self)
            check.allContainers(Int64.self)
            check.allContainers(Date.self)
            check.allContainers(Data.self)
            check.allContainers(URL.self)
            check.allContainers(TransactionType.self)
            check.allContainers(Amount.self)
            check.allContainers(Inner.self)
            // `AutomergeDecoder` traps on a negative value read as unsigned (see the test below).
            if !stored.hasNegativeInteger {
                check.allContainers(UInt.self)
                check.allContainers(UInt64.self)
            }
        }
    }

    func testIntegerOutOfRange_ThrowsInsteadOfTrapping() throws {
        let cases: [(Stored, (DocumentValue) throws -> Void)] = [
            (.scalar(.Int(300)), { _ = try DocumentValueDecoder.decode(Keyed<Int8>.self, from: $0) }),
            (.scalar(.Int(-1)), { _ = try DocumentValueDecoder.decode(Keyed<UInt>.self, from: $0) }),
            (.scalar(.Uint(.max)), { _ = try DocumentValueDecoder.decode(Keyed<Int>.self, from: $0) }),
            (.scalar(.Uint(300)), { _ = try DocumentValueDecoder.decode(Keyed<Single<UInt8>>.self, from: $0) }),
            (.list([.Int(300)]), { _ = try DocumentValueDecoder.decode(Keyed<[Int8]>.self, from: $0) }),
            (.list([.Uint(.max)]), { _ = try DocumentValueDecoder.decode(KeyedList<Int64>.self, from: $0) })
        ]
        for (stored, decode) in cases {
            let document = Document()
            try stored.put(into: document, key: Constants.key)
            let snapshot = try DocumentValue(.Object(ObjId.ROOT, .Map), in: document)
            XCTAssertThrowsError(try decode(snapshot), "\(stored)") { error in
                guard case DecodingError.dataCorrupted(_)? = error as? DecodingError else {
                    return XCTFail("\(stored): expected dataCorrupted, got \(error)")
                }
            }
        }
    }

    func testDocumentValue_ReadsNestedObjects() throws {
        let document = Document()
        let map = try document.putObject(obj: .ROOT, key: "map", ty: .Map)
        let list = try document.putObject(obj: map, key: "list", ty: .List)
        try document.insert(obj: list, index: 0, value: .Int(1))
        let text = try document.insertObject(obj: list, index: 1, ty: .Text)
        try document.updateText(obj: text, value: "hello")

        let value = try DocumentValue(.Object(ObjId.ROOT, .Map), in: document)

        XCTAssertEqual(value, .map(["map": .map(["list": .list([.scalar(.Int(1)), .text("hello")])])]))
    }
}

// MARK: - Private Methods

private extension DocumentValueDecoderTests {
    enum Constants {
        static let key = "value"
        static let date = Date(timeIntervalSince1970: 1_700_000_000)
        static let storedValues: [Stored] = [
            .missing,
            .scalar(.Null),
            .scalar(.Boolean(true)),
            .scalar(.String("https://example.com")),
            .scalar(.String("expense")),
            .scalar(.Int(5)),
            .scalar(.Int(-5)),
            .scalar(.Uint(7)),
            .scalar(.F64(1.5)),
            .scalar(.Timestamp(date)),
            .scalar(.Bytes(Data([1, 2]))),
            .scalar(.Counter(3)),
            .list([.String("a"), .String("b")]),
            .list([.Int(1), .Uint(2)]),
            .list([.Null, .String("x")]),
            .list([.F64(2.5)]),
            .list([]),
            .map(["a": .Int(1)]),
            .map([:]),
            .text("expense")
        ]
    }
}

/// A value stored at a root key of a test document.
private enum Stored: CustomStringConvertible {
    case missing
    case scalar(ScalarValue)
    case list([ScalarValue])
    case map([String: ScalarValue])
    case text(String)

    // MARK: - Public Variables

    var description: String {
        switch self {
        case .missing: "missing"
        case .scalar(let value): "\(value)"
        case .list(let values): "list \(values)"
        case .map(let entries): "map \(entries)"
        case .text(let text): "text \(text)"
        }
    }

    var hasNegativeInteger: Bool {
        let scalars: [ScalarValue] = switch self {
        case .scalar(let value): [value]
        case .list(let values): values
        case .map(let entries): Array(entries.values)
        case .missing, .text: []
        }
        return scalars.contains { scalar in
            guard case .Int(let value) = scalar else { return false }
            return value < 0
        }
    }

    // MARK: - Public Methods

    func put(into document: Document, key: String) throws {
        switch self {
        case .missing:
            break
        case .scalar(let value):
            try document.put(obj: .ROOT, key: key, value: value)
        case .list(let values):
            let list = try document.putObject(obj: .ROOT, key: key, ty: .List)
            for (index, value) in values.enumerated() {
                try document.insert(obj: list, index: UInt64(index), value: value)
            }
        case .map(let entries):
            let map = try document.putObject(obj: .ROOT, key: key, ty: .Map)
            for (entryKey, value) in entries {
                try document.put(obj: map, key: entryKey, value: value)
            }
        case .text(let text):
            let object = try document.putObject(obj: .ROOT, key: key, ty: .Text)
            try document.updateText(obj: object, value: text)
        }
    }
}

/// Decodes one stored value with both decoders and compares the outcomes.
private struct OutcomeCheck {
    // MARK: - Public Variables

    let document: Document
    let snapshot: DocumentValue
    let label: String

    // MARK: - Public Methods

    /// `T` through a keyed, an optional, a single-value and an unkeyed container, and as `[T]`.
    func allContainers<T: Decodable & Equatable>(_ type: T.Type, file: StaticString = #filePath, line: UInt = #line) {
        same(Keyed<T>.self, file: file, line: line)
        same(KeyedOptional<T>.self, file: file, line: line)
        same(Keyed<Single<T>>.self, file: file, line: line)
        same(KeyedList<T>.self, file: file, line: line)
        same(Keyed<[T]>.self, file: file, line: line)
    }

    func same<W: Decodable & Equatable>(_ type: W.Type, file: StaticString, line: UInt) {
        let old = Result { try AutomergeDecoder(doc: document).decode(W.self) }
        let new = Result { try DocumentValueDecoder.decode(W.self, from: snapshot) }
        switch (old, new) {
        case (.success(let oldValue), .success(let newValue)):
            XCTAssertEqual(newValue, oldValue, "\(label) as \(W.self)", file: file, line: line)
        case (.failure, .failure):
            break
        default:
            XCTFail("\(label) as \(W.self): AutomergeDecoder \(old), DocumentValueDecoder \(new)", file: file, line: line)
        }
    }
}

/// `T` at the key "value". The fields of a generic type decode through the container's generic
/// `decode<T>`, which reads a primitive through `T(from:)` and a single-value container; these
/// wrappers call the concrete overloads (`decode(Bool.self, forKey:)`), as an entity's own fields do.
private struct Keyed<T: Decodable & Equatable>: Decodable, Equatable {
    // MARK: - Public Variables

    let value: T

    // MARK: - Constructors

    init(from decoder: Decoder) throws {
        value = try Concrete.keyed(T.self, decoder.container(keyedBy: ValueKey.self), .value)
    }
}

private struct KeyedOptional<T: Decodable & Equatable>: Decodable, Equatable {
    // MARK: - Public Variables

    let value: T?

    // MARK: - Constructors

    init(from decoder: Decoder) throws {
        value = try Concrete.keyedIfPresent(T.self, decoder.container(keyedBy: ValueKey.self), .value)
    }
}

/// Elements read with the unkeyed container's concrete overloads (`[T]` itself uses the generic one).
private struct KeyedList<T: Decodable & Equatable>: Decodable, Equatable {
    // MARK: - Public Variables

    let value: [T]

    // MARK: - Constructors

    init(from decoder: Decoder) throws {
        var list = try decoder.container(keyedBy: ValueKey.self).nestedUnkeyedContainer(forKey: .value)
        var elements: [T] = []
        while !list.isAtEnd {
            elements.append(try Concrete.unkeyed(T.self, &list))
        }
        value = elements
    }
}

private enum ValueKey: String, CodingKey {
    case value
}

/// Calls a container's concrete overload for a primitive `T`, its generic one otherwise.
private enum Concrete {
    static func keyed<T: Decodable, Key: CodingKey>(
        _ type: T.Type,
        _ container: KeyedDecodingContainer<Key>,
        _ key: Key
    ) throws -> T {
        let value: Any = switch type {
        case is Bool.Type: try container.decode(Bool.self, forKey: key)
        case is String.Type: try container.decode(String.self, forKey: key)
        case is Double.Type: try container.decode(Double.self, forKey: key)
        case is Float.Type: try container.decode(Float.self, forKey: key)
        case is Int.Type: try container.decode(Int.self, forKey: key)
        case is Int8.Type: try container.decode(Int8.self, forKey: key)
        case is Int64.Type: try container.decode(Int64.self, forKey: key)
        case is UInt.Type: try container.decode(UInt.self, forKey: key)
        case is UInt64.Type: try container.decode(UInt64.self, forKey: key)
        default: try container.decode(type, forKey: key)
        }
        return try cast(value)
    }

    static func keyedIfPresent<T: Decodable, Key: CodingKey>(
        _ type: T.Type,
        _ container: KeyedDecodingContainer<Key>,
        _ key: Key
    ) throws -> T? {
        let value: Any? = switch type {
        case is Bool.Type: try container.decodeIfPresent(Bool.self, forKey: key)
        case is String.Type: try container.decodeIfPresent(String.self, forKey: key)
        case is Double.Type: try container.decodeIfPresent(Double.self, forKey: key)
        case is Float.Type: try container.decodeIfPresent(Float.self, forKey: key)
        case is Int.Type: try container.decodeIfPresent(Int.self, forKey: key)
        case is Int8.Type: try container.decodeIfPresent(Int8.self, forKey: key)
        case is Int64.Type: try container.decodeIfPresent(Int64.self, forKey: key)
        case is UInt.Type: try container.decodeIfPresent(UInt.self, forKey: key)
        case is UInt64.Type: try container.decodeIfPresent(UInt64.self, forKey: key)
        default: try container.decodeIfPresent(type, forKey: key)
        }
        return try value.map(cast)
    }

    static func unkeyed<T: Decodable>(_ type: T.Type, _ container: inout UnkeyedDecodingContainer) throws -> T {
        let value: Any = switch type {
        case is Bool.Type: try container.decode(Bool.self)
        case is String.Type: try container.decode(String.self)
        case is Double.Type: try container.decode(Double.self)
        case is Float.Type: try container.decode(Float.self)
        case is Int.Type: try container.decode(Int.self)
        case is Int8.Type: try container.decode(Int8.self)
        case is Int64.Type: try container.decode(Int64.self)
        case is UInt.Type: try container.decode(UInt.self)
        case is UInt64.Type: try container.decode(UInt64.self)
        default: try container.decode(type)
        }
        return try cast(value)
    }

    static func cast<T>(_ value: Any) throws -> T {
        guard let typed = value as? T else {
            throw DecodingError.typeMismatch(T.self, .init(codingPath: [], debugDescription: "Decoded \(value)"))
        }
        return typed
    }
}

/// Reads `T` through a single-value container, as `Amount` and enums do.
private struct Single<T: Decodable & Equatable>: Decodable, Equatable {
    // MARK: - Public Variables

    let inner: T

    // MARK: - Constructors

    init(from decoder: Decoder) throws {
        inner = try decoder.singleValueContainer().decode(T.self)
    }
}

private struct Inner: Decodable, Equatable {
    let a: Int
}
