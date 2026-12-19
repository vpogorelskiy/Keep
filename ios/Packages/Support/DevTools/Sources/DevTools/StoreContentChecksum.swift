#if ALLOW_IAP_BYPASS
import CryptoKit
import Foundation
import StorageApi

/// The document content checksum for the Data Store Inspector.
///
/// The checksum covers **logical content**, not file bytes: Automerge file bytes differ between
/// devices with identical data (actor ids, op order, save chunks), and SQLite bytes differ with
/// rowids and page layout. Entities are therefore read back through the normal decoding path,
/// canonicalized, and hashed; two devices with the same synced content produce the same checksum
/// regardless of where the file lives. If another platform gets the same inspector one day, this
/// algorithm is what must be specified (then in `docs/contracts/`), or its checksums won't compare.
enum StoreContentChecksum {
    /// One collection's checksum over its live entities and tombstones.
    ///
    /// - Entities sorted by id, each contributing its id and canonical bytes. A broken entity that
    ///      the reader skips (logged there) is simply absent; a live count that disagrees with the
    ///      collection map's ids is itself a finding.
    /// - Tombstones are part of the synced content: a device that deleted an entity must produce a
    ///      different checksum, so the sorted tombstone ids are folded in.
    static func collectionChecksum<T>(
        collection: DocumentCollection,
        entities: [T],
        tombstoneIds: Set<String>
    ) throws -> String where T: Codable, T: Identifiable, T.ID == String {
        var hasher = SHA256()
        hasher.update(data: Data(collection.rawValue.utf8))
        hasher.update(data: Data("\n".utf8))
        let sortedEntities = entities.sorted { $0.id < $1.id }
        hasher.update(data: Data("\(sortedEntities.count)\n".utf8))
        hasher.update(data: Data("\(tombstoneIds.count)\n".utf8))
        for entity in sortedEntities {
            hasher.update(data: Data(entity.id.utf8))
            hasher.update(data: Data("\n".utf8))
            hasher.update(data: try canonicalData(of: entity))
        }
        for id in tombstoneIds.sorted() {
            hasher.update(data: Data("tombstone\n".utf8))
            hasher.update(data: Data(id.utf8))
            hasher.update(data: Data("\n".utf8))
        }
        return hex(of: hasher.finalize())
    }

    /// The document's checksum: every collection's name and checksum, in
    /// `DocumentCollection.allCases` order.
    static func documentChecksum(perCollection: [(collection: DocumentCollection, checksumHex: String)]) -> String {
        var hasher = SHA256()
        for entry in perCollection {
            hasher.update(data: Data(entry.collection.rawValue.utf8))
            hasher.update(data: Data("\n".utf8))
            hasher.update(data: Data(entry.checksumHex.utf8))
        }
        return hex(of: hasher.finalize())
    }

    static func hex(of digest: SHA256Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Canonical entity bytes

    /// The canonical form of an entity: JSON with object keys sorted and array elements sorted.
    ///
    /// Array fields of synced entities are set-valued (a transaction's tags): a Swift `Set`
    /// iterates in per-process random order, and an Automerge list can merge in a different order on
    /// each device, so arrays are sorted element-wise. Everything else is JSON as `JSONEncoder`
    /// produces it, parsed and re-serialized deterministically.
    static func canonicalData<T: Codable>(of entity: T) throws -> Data {
        try CanonicalJSON.bytes(of: JSONParser.parse(JSONEncoder().encode(entity)))
    }
}

/// A JSON tree and its canonical serialization.
private enum CanonicalJSON {
    indirect enum Value {
        case null
        case bool(Bool)
        case int(Int64)
        case double(Double)
        case string(String)
        case array([Value])
        case object([String: Value])
    }

    static func bytes(of value: Value) -> Data {
        switch value {
        case .null: return Data("null".utf8)
        case .bool(let bool): return Data((bool ? "true" : "false").utf8)
        case .int(let int): return Data("\(int)".utf8)
        case .double(let double): return Data("\(double)".utf8)
        case .string(let string): return Data(quoted(string).utf8)
        case .array(let elements):
            let elementBytes = elements.map(bytes).sorted(by: lexicographicallyLessThan)
            return Data("[".utf8) + elementBytes.joined(separator: Data(",".utf8)) + Data("]".utf8)
        case .object(let members):
            let memberBytes = members
                .sorted { $0.key < $1.key }
                .map { Data(quoted($0.key).utf8) + Data(":".utf8) + bytes(of: $0.value) }
            return Data("{".utf8) + memberBytes.joined(separator: Data(",".utf8)) + Data("}".utf8)
        }
    }
}

// MARK: - Private Methods

private extension CanonicalJSON {
    static func lexicographicallyLessThan(_ lhs: Data, _ rhs: Data) -> Bool {
        for (left, right) in zip(lhs, rhs) where left != right {
            return left < right
        }
        return lhs.count < rhs.count
    }

    /// A JSON string literal with the mandatory escapes; deterministic for a given string.
    static func quoted(_ string: String) -> String {
        var quoted = "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"": quoted += "\\\""
            case "\\": quoted += "\\\\"
            case "\n": quoted += "\\n"
            case "\r": quoted += "\\r"
            case "\t": quoted += "\\t"
            default:
                if scalar.value < 0x20 {
                    quoted += String(format: "\\u%04x", scalar.value)
                } else {
                    quoted.unicodeScalars.append(scalar)
                }
            }
        }
        return quoted + "\""
    }
}

/// A JSON parser over exactly what `JSONEncoder` emits: no `NSNumber` type quirks, no
/// `JSONSerialization` behavior to depend on. Numbers with `.`, `e` or `E` are doubles, the rest
/// Int64 — the same rule on every device.
private struct JSONParser {
    private let bytes: [UInt8]
    private var index = 0

    init(data: Data) {
        bytes = [UInt8](data)
    }

    static func parse(_ data: Data) throws -> CanonicalJSON.Value {
        var parser = JSONParser(data: data)
        let value = try parser.parseValue()
        try parser.skipWhitespace()
        guard parser.index == parser.bytes.count else { throw ParseError.trailingContent }
        return value
    }

    private enum ParseError: Error {
        case unexpectedEnd
        case expectedKey
        case expectedColon
        case expectedCommaOrEnd
        case invalidEscape
        case invalidNumber
        case invalidLiteral(String)
        case invalidUTF8
        case loneSurrogate
        case trailingContent
    }
}

// MARK: - Grammar

private extension JSONParser {
    mutating func parseValue() throws -> CanonicalJSON.Value {
        try skipWhitespace()
        guard index < bytes.count else { throw ParseError.unexpectedEnd }
        switch bytes[index] {
        case UInt8(ascii: "{"): return try parseObject()
        case UInt8(ascii: "["): return try parseArray()
        case UInt8(ascii: "\""): return .string(try parseString())
        case UInt8(ascii: "t"): return try literal("true", .bool(true))
        case UInt8(ascii: "f"): return try literal("false", .bool(false))
        case UInt8(ascii: "n"): return try literal("null", .null)
        default: return try parseNumber()
        }
    }

    mutating func parseObject() throws -> CanonicalJSON.Value {
        index += 1 // "{"
        var members: [String: CanonicalJSON.Value] = [:]
        try skipWhitespace()
        if try peek() == UInt8(ascii: "}") { index += 1; return .object(members) }
        while true {
            try skipWhitespace()
            guard try peek() == UInt8(ascii: "\"") else { throw ParseError.expectedKey }
            let key = try parseString()
            try skipWhitespace()
            guard try peek() == UInt8(ascii: ":") else { throw ParseError.expectedColon }
            index += 1
            members[key] = try parseValue()
            try skipWhitespace()
            let separator = try peek()
            if separator == UInt8(ascii: ",") { index += 1; continue }
            if separator == UInt8(ascii: "}") { index += 1; return .object(members) }
            throw ParseError.expectedCommaOrEnd
        }
    }

    mutating func parseArray() throws -> CanonicalJSON.Value {
        index += 1 // "["
        var elements: [CanonicalJSON.Value] = []
        try skipWhitespace()
        if try peek() == UInt8(ascii: "]") { index += 1; return .array(elements) }
        while true {
            elements.append(try parseValue())
            try skipWhitespace()
            let separator = try peek()
            if separator == UInt8(ascii: ",") { index += 1; continue }
            if separator == UInt8(ascii: "]") { index += 1; return .array(elements) }
            throw ParseError.expectedCommaOrEnd
        }
    }

    mutating func parseString() throws -> String {
        index += 1 // opening quote
        var scalars = String.UnicodeScalarView()
        while index < bytes.count {
            let byte = bytes[index]
            if byte == UInt8(ascii: "\"") {
                index += 1
                return String(scalars)
            }
            if byte == UInt8(ascii: "\\") {
                index += 1
                try appendEscape(into: &scalars)
                continue
            }
            try appendUTF8Sequence(into: &scalars)
        }
        throw ParseError.unexpectedEnd
    }

    /// One UTF-8 sequence for the next character, appended to `scalars`.
    mutating func appendUTF8Sequence(into scalars: inout String.UnicodeScalarView) throws {
        let sequenceLength = try utf8SequenceLength(startingWith: bytes[index])
        guard index + sequenceLength <= bytes.count else { throw ParseError.unexpectedEnd }
        let sequence = Array(bytes[index..<(index + sequenceLength)])
        guard let text = String(bytes: sequence, encoding: .utf8),
              let scalar = text.unicodeScalars.first,
              text.unicodeScalars.count == 1
        else { throw ParseError.invalidUTF8 }
        scalars.append(scalar)
        index += sequenceLength
    }

    /// The escape after a backslash, appended to `scalars`; the backslash is already consumed.
    mutating func appendEscape(into scalars: inout String.UnicodeScalarView) throws {
        guard index < bytes.count else { throw ParseError.unexpectedEnd }
        let escape = bytes[index]
        index += 1
        if let scalar = JSONParserConstants.escapeScalars[escape] {
            scalars.append(scalar)
            return
        }
        guard escape == UInt8(ascii: "u") else { throw ParseError.invalidEscape }
        scalars.append(try parseUnicodeEscape())
    }

    mutating func parseUnicodeEscape() throws -> UnicodeScalar {
        let high = try parseHex4()
        // A surrogate pair is two \u escapes; a lone surrogate is invalid here (the encoder emits
        // valid UTF-8-as-escapes for it, which this path never sees).
        if high >= 0xD800, high <= 0xDBFF {
            guard try peek() == UInt8(ascii: "\\"), bytes[(index + 1)...].first == UInt8(ascii: "u") else {
                throw ParseError.loneSurrogate
            }
            index += 2
            let low = try parseHex4()
            guard low >= 0xDC00, low <= 0xDFFF else { throw ParseError.loneSurrogate }
            let combined = 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00)
            guard let scalar = UnicodeScalar(combined) else { throw ParseError.invalidUTF8 }
            return scalar
        }
        guard let scalar = UnicodeScalar(high) else { throw ParseError.invalidUTF8 }
        return scalar
    }

    mutating func parseHex4() throws -> Int {
        guard index + 4 <= bytes.count else { throw ParseError.unexpectedEnd }
        var value = 0
        for digit in bytes[index..<(index + 4)] {
            value <<= 4
            switch digit {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): value += Int(digit - UInt8(ascii: "0"))
            case UInt8(ascii: "a")...UInt8(ascii: "f"): value += Int(digit - UInt8(ascii: "a")) + 10
            case UInt8(ascii: "A")...UInt8(ascii: "F"): value += Int(digit - UInt8(ascii: "A")) + 10
            default: throw ParseError.invalidEscape
            }
        }
        index += 4
        return value
    }

    mutating func parseNumber() throws -> CanonicalJSON.Value {
        let start = index
        while index < bytes.count {
            let byte = bytes[index]
            if byte == UInt8(ascii: "-")
                || byte == UInt8(ascii: "+")
                || byte == UInt8(ascii: ".")
                || byte == UInt8(ascii: "e")
                || byte == UInt8(ascii: "E")
                || (byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9")) {
                index += 1
                continue
            }
            break
        }
        guard index > start else { throw ParseError.invalidNumber }
        guard let text = String(bytes: Array(bytes[start..<index]), encoding: .utf8) else {
            throw ParseError.invalidNumber
        }
        if text.contains(".") || text.contains("e") || text.contains("E") {
            guard let double = Double(text) else { throw ParseError.invalidNumber }
            return .double(double)
        }
        guard let int = Int64(text) else { throw ParseError.invalidNumber }
        return .int(int)
    }

    mutating func literal(_ text: String, _ value: CanonicalJSON.Value) throws -> CanonicalJSON.Value {
        let literalBytes = [UInt8](text.utf8)
        guard index + literalBytes.count <= bytes.count,
              Array(bytes[index..<(index + literalBytes.count)]) == literalBytes
        else { throw ParseError.invalidLiteral(text) }
        index += literalBytes.count
        return value
    }

    // MARK: - Byte helpers

    mutating func skipWhitespace() throws {
        while index < bytes.count {
            switch bytes[index] {
            case UInt8(ascii: " "), UInt8(ascii: "\t"), UInt8(ascii: "\n"), UInt8(ascii: "\r"):
                index += 1
            default:
                return
            }
        }
    }

    func peek() throws -> UInt8 {
        guard index < bytes.count else { throw ParseError.unexpectedEnd }
        return bytes[index]
    }

    func utf8SequenceLength(startingWith first: UInt8) throws -> Int {
        switch first {
        case 0x00...0x7F: return 1
        case 0xC0...0xDF: return 2
        case 0xE0...0xEF: return 3
        case 0xF0...0xF7: return 4
        default: throw ParseError.invalidUTF8
        }
    }
}

/// An extension can't declare a nested `Constants` type for the parser.
private enum JSONParserConstants {
    /// The single-character escapes, keyed by the byte after the backslash.
    static let escapeScalars: [UInt8: UnicodeScalar] = [
        UInt8(ascii: "\""): "\"",
        UInt8(ascii: "\\"): "\\",
        UInt8(ascii: "/"): "/",
        UInt8(ascii: "b"): UnicodeScalar(0x08),
        UInt8(ascii: "f"): UnicodeScalar(0x0C),
        UInt8(ascii: "n"): "\n",
        UInt8(ascii: "r"): "\r",
        UInt8(ascii: "t"): "\t"
    ]
}
#endif
