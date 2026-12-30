import Automerge
import Foundation

/// Decodes a `Decodable` value from a `DocumentValue` snapshot.
///
/// It follows the conversion rules of automerge-swift's `AutomergeDecoder` (0.7.2), so an entity
/// decodes from a snapshot exactly as it decoded from the document, quirks included:
/// - keyed and unkeyed integers accept `.Int` and `.Uint`; a single value accepts only the matching
///   sign (`.Int` for signed types such as `Amount`'s `Int64`, `.Uint` for unsigned ones);
/// - a keyed `Double`/`Float` accepts `.F64` and `.Int`, an unkeyed or single one only `.F64`;
/// - `Date` needs `.Timestamp`, `Data` needs `.Bytes`, `URL` a parseable `.String`;
/// - a Text object decodes as `String` only through a single-value container;
/// - a missing value read through a single-value container is `.Null`.
///
/// One deliberate difference: an integer that doesn't fit its type throws a `DecodingError`, where
/// `AutomergeDecoder` traps. The document comes from other devices and app versions, so its numbers
/// are not trusted. `Counter` and `AutomergeText` are live references into a document and can't be
/// decoded from a snapshot; no synced entity uses them.
struct DocumentValueDecoder: Decoder {
    // MARK: - Public Variables

    let codingPath: [CodingKey]
    let userInfo: [CodingUserInfoKey: Any] = [:]

    // MARK: - Constructors

    init(
        value: DocumentValue?,
        codingPath: [CodingKey]
    ) {
        self.value = value
        self.codingPath = codingPath
    }

    // MARK: - Public Methods

    static func decode<T: Decodable>(
        _ type: T.Type,
        from value: DocumentValue,
        codingPath: [CodingKey] = []
    ) throws -> T {
        try T(from: DocumentValueDecoder(value: value, codingPath: codingPath))
    }

    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        guard case .map(let entries) = value else {
            throw DocumentValueConversion.mismatch([String: Any].self, value, codingPath)
        }
        return KeyedDecodingContainer(DocumentValueKeyedContainer<Key>(entries: entries, codingPath: codingPath))
    }

    func unkeyedContainer() throws -> UnkeyedDecodingContainer {
        guard case .list(let elements) = value else {
            throw DocumentValueConversion.mismatch([Any].self, value, codingPath)
        }
        return DocumentValueUnkeyedContainer(elements: elements, codingPath: codingPath)
    }

    func singleValueContainer() throws -> SingleValueDecodingContainer {
        DocumentValueSingleValueContainer(decoder: self, value: value)
    }

    // MARK: - Private Variables

    private let value: DocumentValue?
}

// MARK: - Keyed container

private struct DocumentValueKeyedContainer<Key: CodingKey>: KeyedDecodingContainerProtocol {
    // MARK: - Public Variables

    let entries: [String: DocumentValue]
    let codingPath: [CodingKey]

    var allKeys: [Key] { entries.keys.compactMap { Key(stringValue: $0) } }

    // MARK: - Public Methods

    func contains(_ key: Key) -> Bool { entries[key.stringValue] != nil }

    func decodeNil(forKey key: Key) throws -> Bool { try value(forKey: key) == .scalar(.Null) }

    func decode(_ type: Bool.Type, forKey key: Key) throws -> Bool {
        guard case .scalar(.Boolean(let bool)) = try value(forKey: key) else { throw mismatch(type, key) }
        return bool
    }

    func decode(_ type: String.Type, forKey key: Key) throws -> String {
        guard case .scalar(.String(let string)) = try value(forKey: key) else { throw mismatch(type, key) }
        return string
    }

    func decode(_ type: Double.Type, forKey key: Key) throws -> Double { try number(type, forKey: key) }
    func decode(_ type: Float.Type, forKey key: Key) throws -> Float { try number(type, forKey: key) }
    func decode(_ type: Int.Type, forKey key: Key) throws -> Int { try integer(type, forKey: key) }
    func decode(_ type: Int8.Type, forKey key: Key) throws -> Int8 { try integer(type, forKey: key) }
    func decode(_ type: Int16.Type, forKey key: Key) throws -> Int16 { try integer(type, forKey: key) }
    func decode(_ type: Int32.Type, forKey key: Key) throws -> Int32 { try integer(type, forKey: key) }
    func decode(_ type: Int64.Type, forKey key: Key) throws -> Int64 { try integer(type, forKey: key) }
    func decode(_ type: UInt.Type, forKey key: Key) throws -> UInt { try integer(type, forKey: key) }
    func decode(_ type: UInt8.Type, forKey key: Key) throws -> UInt8 { try integer(type, forKey: key) }
    func decode(_ type: UInt16.Type, forKey key: Key) throws -> UInt16 { try integer(type, forKey: key) }
    func decode(_ type: UInt32.Type, forKey key: Key) throws -> UInt32 { try integer(type, forKey: key) }
    func decode(_ type: UInt64.Type, forKey key: Key) throws -> UInt64 { try integer(type, forKey: key) }

    func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
        if let special = try DocumentValueConversion.special(type, from: { try value(forKey: key) }, path(key)) {
            return special
        }
        return try T(from: decoder(forKey: key))
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy type: NestedKey.Type,
        forKey key: Key
    ) throws -> KeyedDecodingContainer<NestedKey> {
        try decoder(forKey: key).container(keyedBy: type)
    }

    func nestedUnkeyedContainer(forKey key: Key) throws -> UnkeyedDecodingContainer {
        try decoder(forKey: key).unkeyedContainer()
    }

    func superDecoder() throws -> Decoder {
        DocumentValueDecoder(value: .map(entries), codingPath: codingPath)
    }

    func superDecoder(forKey key: Key) throws -> Decoder {
        try superDecoder()
    }
}

private extension DocumentValueKeyedContainer {
    func path(_ key: Key) -> [CodingKey] { codingPath + [key] }

    func decoder(forKey key: Key) -> DocumentValueDecoder {
        DocumentValueDecoder(value: entries[key.stringValue], codingPath: path(key))
    }

    func value(forKey key: Key) throws -> DocumentValue {
        guard let value = entries[key.stringValue] else {
            throw DecodingError.keyNotFound(key, .init(
                codingPath: codingPath,
                debugDescription: "No value associated with key \(key.stringValue)."
            ))
        }
        return value
    }

    func mismatch(_ type: Any.Type, _ key: Key) -> DecodingError {
        DocumentValueConversion.mismatch(type, entries[key.stringValue], path(key))
    }

    func integer<T: FixedWidthInteger>(_ type: T.Type, forKey key: Key) throws -> T {
        switch try value(forKey: key) {
        case .scalar(.Int(let value)):
            return try DocumentValueConversion.exactly(type, value, path(key))
        case .scalar(.Uint(let value)):
            return try DocumentValueConversion.exactly(type, value, path(key))
        default:
            throw mismatch(type, key)
        }
    }

    /// `.F64` or `.Int`, converted through its description, as `AutomergeDecoder` does.
    func number<T: LosslessStringConvertible>(_ type: T.Type, forKey key: Key) throws -> T {
        let description: String
        switch try value(forKey: key) {
        case .scalar(.F64(let number)):
            description = number.description
        case .scalar(.Int(let number)):
            description = number.description
        default:
            throw mismatch(type, key)
        }
        guard let number = T(description) else {
            throw DecodingError.dataCorruptedError(
                forKey: key,
                in: self,
                debugDescription: "Number <\(description)> does not fit in \(T.self)."
            )
        }
        return number
    }
}

// MARK: - Unkeyed container

private struct DocumentValueUnkeyedContainer: UnkeyedDecodingContainer {
    // MARK: - Public Variables

    let elements: [DocumentValue]
    let codingPath: [CodingKey]
    private(set) var currentIndex = 0

    var count: Int? { elements.count }
    var isAtEnd: Bool { currentIndex >= elements.count }

    // MARK: - Constructors

    init(
        elements: [DocumentValue],
        codingPath: [CodingKey]
    ) {
        self.elements = elements
        self.codingPath = codingPath
    }

    // MARK: - Public Methods

    mutating func decodeNil() throws -> Bool {
        guard try next(Never.self) == .scalar(.Null) else { return false }
        currentIndex += 1
        return true
    }

    mutating func decode(_ type: Bool.Type) throws -> Bool {
        guard case .scalar(.Boolean(let bool)) = try next(type) else { throw mismatch(type) }
        currentIndex += 1
        return bool
    }

    mutating func decode(_ type: String.Type) throws -> String {
        guard case .scalar(.String(let string)) = try next(type) else { throw mismatch(type) }
        currentIndex += 1
        return string
    }

    mutating func decode(_ type: Double.Type) throws -> Double { try floatingPoint(type) }
    mutating func decode(_ type: Float.Type) throws -> Float { try floatingPoint(type) }
    mutating func decode(_ type: Int.Type) throws -> Int { try integer(type) }
    mutating func decode(_ type: Int8.Type) throws -> Int8 { try integer(type) }
    mutating func decode(_ type: Int16.Type) throws -> Int16 { try integer(type) }
    mutating func decode(_ type: Int32.Type) throws -> Int32 { try integer(type) }
    mutating func decode(_ type: Int64.Type) throws -> Int64 { try integer(type) }
    mutating func decode(_ type: UInt.Type) throws -> UInt { try integer(type) }
    mutating func decode(_ type: UInt8.Type) throws -> UInt8 { try integer(type) }
    mutating func decode(_ type: UInt16.Type) throws -> UInt16 { try integer(type) }
    mutating func decode(_ type: UInt32.Type) throws -> UInt32 { try integer(type) }
    mutating func decode(_ type: UInt64.Type) throws -> UInt64 { try integer(type) }

    mutating func decode<T: Decodable>(_ type: T.Type) throws -> T {
        let value = try next(type)
        let result = try DocumentValueConversion.special(type, from: { value }, elementPath)
            ?? T(from: DocumentValueDecoder(value: value, codingPath: elementPath))
        currentIndex += 1
        return result
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type) throws -> KeyedDecodingContainer<NestedKey> {
        let container = try DocumentValueDecoder(value: try next(type), codingPath: elementPath).container(keyedBy: type)
        currentIndex += 1
        return container
    }

    mutating func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer {
        let container = try DocumentValueDecoder(value: try next([Any].self), codingPath: elementPath).unkeyedContainer()
        currentIndex += 1
        return container
    }

    mutating func superDecoder() throws -> Decoder {
        DocumentValueDecoder(value: .list(elements), codingPath: codingPath)
    }
}

private extension DocumentValueUnkeyedContainer {
    var elementPath: [CodingKey] { codingPath + [AnyCodingKey(UInt64(currentIndex))] }

    func next<T>(_ type: T.Type) throws -> DocumentValue {
        guard !isAtEnd else {
            throw DecodingError.valueNotFound(type, .init(
                codingPath: elementPath,
                debugDescription: "Unkeyed container is at end."
            ))
        }
        return elements[currentIndex]
    }

    func mismatch(_ type: Any.Type) -> DecodingError {
        DocumentValueConversion.mismatch(type, isAtEnd ? nil : elements[currentIndex], elementPath)
    }

    mutating func integer<T: FixedWidthInteger>(_ type: T.Type) throws -> T {
        let result: T
        switch try next(type) {
        case .scalar(.Int(let value)):
            result = try DocumentValueConversion.exactly(type, value, elementPath)
        case .scalar(.Uint(let value)):
            result = try DocumentValueConversion.exactly(type, value, elementPath)
        default:
            throw mismatch(type)
        }
        currentIndex += 1
        return result
    }

    /// Only `.F64`, converted through its description, as `AutomergeDecoder` does.
    mutating func floatingPoint<T: LosslessStringConvertible>(_ type: T.Type) throws -> T {
        guard case .scalar(.F64(let double)) = try next(type) else { throw mismatch(type) }
        guard let number = T(double.description) else {
            throw DecodingError.dataCorruptedError(in: self, debugDescription: "<\(double)> does not fit in \(T.self).")
        }
        currentIndex += 1
        return number
    }
}

// MARK: - Single value container

private struct DocumentValueSingleValueContainer: SingleValueDecodingContainer {
    // MARK: - Public Variables

    var codingPath: [CodingKey] { decoder.codingPath }

    // MARK: - Constructors

    /// A missing value reads as `.Null` and a Text object as its string, as in `AutomergeDecoder`.
    init(
        decoder: DocumentValueDecoder,
        value: DocumentValue?
    ) {
        self.decoder = decoder
        switch value {
        case nil:
            self.value = .scalar(.Null)
        case .text(let string)?:
            self.value = .scalar(.String(string))
        case let value?:
            self.value = value
        }
    }

    // MARK: - Public Methods

    func decodeNil() -> Bool { value == .scalar(.Null) }

    func decode(_ type: Bool.Type) throws -> Bool {
        guard case .scalar(.Boolean(let bool)) = value else { throw mismatch(type) }
        return bool
    }

    func decode(_ type: String.Type) throws -> String {
        guard case .scalar(.String(let string)) = value else { throw mismatch(type) }
        return string
    }

    func decode(_ type: Double.Type) throws -> Double {
        guard case .scalar(.F64(let double)) = value else { throw mismatch(type) }
        return double
    }

    func decode(_ type: Float.Type) throws -> Float {
        guard case .scalar(.F64(let double)) = value else { throw mismatch(type) }
        return Float(double)
    }

    func decode(_ type: Int.Type) throws -> Int { try signed(type) }
    func decode(_ type: Int8.Type) throws -> Int8 { try signed(type) }
    func decode(_ type: Int16.Type) throws -> Int16 { try signed(type) }
    func decode(_ type: Int32.Type) throws -> Int32 { try signed(type) }
    func decode(_ type: Int64.Type) throws -> Int64 { try signed(type) }
    func decode(_ type: UInt.Type) throws -> UInt { try unsigned(type) }
    func decode(_ type: UInt8.Type) throws -> UInt8 { try unsigned(type) }
    func decode(_ type: UInt16.Type) throws -> UInt16 { try unsigned(type) }
    func decode(_ type: UInt32.Type) throws -> UInt32 { try unsigned(type) }
    func decode(_ type: UInt64.Type) throws -> UInt64 { try unsigned(type) }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        // `AutomergeDecoder` reads a single `URL` through its `Decodable` conformance.
        try DocumentValueConversion.special(type, from: { value }, codingPath, readsURL: false) ?? T(from: decoder)
    }

    // MARK: - Private Variables

    private let decoder: DocumentValueDecoder
    private let value: DocumentValue
}

private extension DocumentValueSingleValueContainer {
    func mismatch(_ type: Any.Type) -> DecodingError {
        DocumentValueConversion.mismatch(type, value, codingPath)
    }

    /// Only `.Int`, as in `AutomergeDecoder`'s single-value container.
    func signed<T: FixedWidthInteger & SignedInteger>(_ type: T.Type) throws -> T {
        guard case .scalar(.Int(let value)) = value else { throw mismatch(type) }
        return try DocumentValueConversion.exactly(type, value, codingPath)
    }

    /// Only `.Uint`, as in `AutomergeDecoder`'s single-value container.
    func unsigned<T: FixedWidthInteger & UnsignedInteger>(_ type: T.Type) throws -> T {
        guard case .scalar(.Uint(let value)) = value else { throw mismatch(type) }
        return try DocumentValueConversion.exactly(type, value, codingPath)
    }
}

// MARK: - Shared conversions

private enum DocumentValueConversion {
    /// Decodes the types `AutomergeDecoder` handles itself, instead of through their `Decodable`
    /// conformance.
    ///
    /// - Returns: `nil` for every other type.
    static func special<T>(
        _ type: T.Type,
        from value: () throws -> DocumentValue,
        _ codingPath: [CodingKey],
        readsURL: Bool = true
    ) throws -> T? {
        switch type {
        case is Date.Type:
            guard case .scalar(.Timestamp(let date)) = try value() else { throw mismatch(type, try value(), codingPath) }
            return date as? T
        case is Data.Type:
            guard case .scalar(.Bytes(let data)) = try value() else { throw mismatch(type, try value(), codingPath) }
            return data as? T
        case is URL.Type where readsURL:
            guard case .scalar(.String(let string)) = try value(), let url = URL(string: string) else {
                throw mismatch(type, try value(), codingPath)
            }
            return url as? T
        case is Counter.Type, is AutomergeText.Type:
            throw DecodingError.typeMismatch(type, .init(
                codingPath: codingPath,
                debugDescription: "\(type) is a live document reference and can't be decoded from a snapshot."
            ))
        default:
            return nil
        }
    }

    static func exactly<T: FixedWidthInteger, Source: BinaryInteger>(
        _ type: T.Type,
        _ value: Source,
        _ codingPath: [CodingKey]
    ) throws -> T {
        guard let result = T(exactly: value) else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: codingPath,
                debugDescription: "\(value) does not fit in \(T.self)."
            ))
        }
        return result
    }

    static func mismatch(_ type: Any.Type, _ value: DocumentValue?, _ codingPath: [CodingKey]) -> DecodingError {
        DecodingError.typeMismatch(type, .init(
            codingPath: codingPath,
            debugDescription: "Expected to decode \(type) but found \(value.map { String(describing: $0) } ?? "nothing")."
        ))
    }
}
