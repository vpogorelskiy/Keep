#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Foundation

/// The one rule that turns an Apple Pay merchant into the id of its `MerchantCategory`
/// (`docs/contracts/sync-document.md` → Merchant categories). Two devices that learn the same
/// merchant offline write the same entity, so the rule must match on every platform:
///
/// 1. whitespace and newlines trimmed, and every inner run of them collapsed to one space (U+0020);
/// 2. lowercased with the root locale's full Unicode rules (Kotlin `lowercase(Locale.ROOT)`, like
///    `TagName`);
/// 3. Unicode NFC;
/// 4. the id is the lowercase hex SHA-256 of the result's UTF-8 bytes.
///
/// "  Pet  Zone Sm " and "pet zone sm" have the same id. A merchant that is empty after step 1 has none.
public enum MerchantKey {
    // MARK: - Public Methods

    /// The normalized merchant (steps 1–3), or nil when nothing is left of it.
    public static func normalized(_ merchant: String) -> String? {
        let words = merchant.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        guard !words.isEmpty else { return nil }
        // Not `lowercased()`: the standard library maps each scalar alone (no final sigma), which
        // Android's `lowercase(Locale.ROOT)` doesn't match.
        return words
            .joined(separator: Constants.separator)
            .lowercased(with: nil)
            .precomposedStringWithCanonicalMapping
    }

    /// The `MerchantCategory` id of `merchant`, or nil when it is empty after normalization.
    public static func id(for merchant: String) -> String? {
        guard let normalized = normalized(merchant) else { return nil }
        return SHA256.hash(data: Data(normalized.utf8))
            .map { String(format: Constants.hexByteFormat, $0) }
            .joined()
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " "
        static let hexByteFormat = "%02x"
    }
}
