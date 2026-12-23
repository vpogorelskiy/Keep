import Foundation

/// Text helpers shared by icon search and suggestions. Text is lowercased and stripped of diacritics, as
/// in `scripts/validate_icon_metadata.py`. Words are runs of letters and digits, so unlike the validator,
/// which keeps hyphenated and apostrophe words whole, a hyphen or apostrophe splits a word here.
enum IconText {
    // MARK: - Public Methods

    /// Lowercased and without diacritics: `"Café"` → `"cafe"`, `"Müll"` → `"mull"`.
    static func normalized(_ text: String) -> String {
        text.lowercased().folding(options: .diacriticInsensitive, locale: nil)
    }

    /// The normalized words of `text`, in order.
    static func words(_ text: String) -> [String] {
        normalized(text)
            .split { !($0.isLetter || $0.isNumber) }
            .map(String.init)
    }

    /// Whether two words differ by at most one insertion, deletion, substitution or swap of
    /// neighbouring letters.
    static func isWithinOneEdit(_ lhs: String, _ rhs: String) -> Bool {
        let left = Array(lhs)
        let right = Array(rhs)
        guard abs(left.count - right.count) <= 1 else { return false }
        if left == right { return true }

        if left.count == right.count {
            let differences = left.indices.filter { left[$0] != right[$0] }
            if differences.count == 1 { return true }
            guard differences.count == 2 else { return false }
            let (first, second) = (differences[0], differences[1])
            return second == first + 1 && left[first] == right[second] && left[second] == right[first]
        }

        let (shorter, longer) = left.count < right.count ? (left, right) : (right, left)
        var shortIndex = 0
        var skipped = false
        for character in longer {
            if shortIndex < shorter.count, shorter[shortIndex] == character {
                shortIndex += 1
            } else if skipped {
                return false
            } else {
                skipped = true
            }
        }
        return true
    }
}
