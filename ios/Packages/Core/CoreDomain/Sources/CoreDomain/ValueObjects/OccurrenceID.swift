#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Foundation

/// The id of the transaction (or draft) a recurring rule makes on a given day.
///
/// It is derived from the payment, not from the rule, so every device and every member with the same
/// payment settings computes the same id: concurrent generation on two devices, or identical private
/// rules of two members, merge into one transaction in the synced document instead of duplicating.
/// The rule's id, name and tags are deliberately not part of it; two truly identical payments on one
/// day merge (accepted).
///
/// **File format contract** (`docs/contracts/sync-document.md`), reproduced exactly by every platform:
/// - a name-based UUID, version 5 (RFC 4122 §4.3, SHA-1), in the namespace
///   `6F1C2B0E-4D8A-5E3B-9C71-2A5D8E4F7B10`;
/// - over the UTF-8 bytes of the name `"<day>|<type>|<amount>|<accountId>|<categoryId>"`:
///   `day` as `yyyy-MM-dd`, `type` the stored type (`expense` / `income`), `amount` the stored integer
///   (`Amount.rawValue`, ten-thousandths, base 10, `-` for negatives, no padding) or empty for Any
///   amount, the account id as stored or empty for Any account, then the category id as stored;
/// - written in the canonical 8-4-4-4-12 hexadecimal form, uppercase (like `UUID().uuidString`).
///
/// Example: `2026-11-16|expense|9000000|acc-1|cat-1` → `9EA5472C-D556-58AD-98D4-C2265E0AC583`.
public enum OccurrenceID {
    // MARK: - Public Variables

    /// Keep's namespace for occurrence ids. Part of the file format: never change it.
    public static let namespace = UUID(uuid: (
        0x6F, 0x1C, 0x2B, 0x0E, 0x4D, 0x8A, 0x5E, 0x3B,
        0x9C, 0x71, 0x2A, 0x5D, 0x8E, 0x4F, 0x7B, 0x10
    ))

    // MARK: - Public Methods

    /// The occurrence id for a payment on `day`.
    public static func make(
        day: CalendarDay,
        type: RecurringRuleType,
        amount: Amount?,
        accountId: String?,
        categoryId: String
    ) -> String {
        uuidV5(name: name(day: day, type: type, amount: amount, accountId: accountId, categoryId: categoryId)).uuidString
    }

    /// The name the id is hashed from (see the type's documentation).
    public static func name(
        day: CalendarDay,
        type: RecurringRuleType,
        amount: Amount?,
        accountId: String?,
        categoryId: String
    ) -> String {
        [
            day.stringValue,
            type.storedValue,
            amount.map { String($0.rawValue) } ?? "",
            accountId ?? "",
            categoryId
        ].joined(separator: Constants.separator)
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = "|"
        static let uuidByteCount = 16
        static let versionByte = 6
        static let variantByte = 8
        static let versionMask: UInt8 = 0x0F
        static let version5: UInt8 = 0x50
        static let variantMask: UInt8 = 0x3F
        static let rfc4122Variant: UInt8 = 0x80
    }
}

// MARK: - Private Methods

private extension OccurrenceID {
    /// The name-based UUID of RFC 4122 §4.3.
    ///
    /// It is SHA-1 over the namespace bytes then the name bytes. The first 16 bytes of the digest are used, with
    /// the version (5) and variant (10xx) bits set.
    static func uuidV5(name: String) -> UUID {
        var hasher = Insecure.SHA1()
        withUnsafeBytes(of: namespace.uuid) { hasher.update(bufferPointer: $0) }
        hasher.update(data: Data(name.utf8))
        var bytes = Array(hasher.finalize().prefix(Constants.uuidByteCount))
        bytes[Constants.versionByte] = (bytes[Constants.versionByte] & Constants.versionMask) | Constants.version5
        bytes[Constants.variantByte] = (bytes[Constants.variantByte] & Constants.variantMask) | Constants.rfc4122Variant
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }
}
