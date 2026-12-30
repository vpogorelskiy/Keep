import Foundation

/// The one rule for tag names, applied wherever a tag is written (`docs/contracts/sync-document.md`).
///
/// Whitespace and newlines trimmed, lowercased with the root locale's full Unicode rules (the same as
/// Kotlin's `lowercase(Locale.ROOT)`, including the Greek final sigma), then Unicode NFC. "  Café\n" and
/// "cafe\u{301}" both become "café". A name that is empty after this is not a tag.
///
/// Tags read from the shared document aren't rewritten: one written by another app keeps its spelling
/// until the user renames it.
public enum TagName {
    // MARK: - Public Methods

    /// The normalized name, or nil when nothing is left of it.
    public static func normalized(_ name: String) -> String? {
        // Not `lowercased()`: the standard library maps each scalar alone (no final sigma), which
        // Android's `lowercase(Locale.ROOT)` doesn't match.
        let normalized = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: nil)
            .precomposedStringWithCanonicalMapping
        return normalized.isEmpty ? nil : normalized
    }

    /// Every name normalized, empty ones dropped and duplicates removed, keeping the first's position.
    public static func normalized(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.compactMap(normalized).filter { seen.insert($0).inserted }
    }
}

/// A tag name that can't be used.
public enum TagNameError: Error, Equatable {
    /// Nothing is left after normalization (`TagName.normalized`).
    case empty
    /// Another tag already has the name. Tags are never merged by a rename.
    case alreadyExists
}
