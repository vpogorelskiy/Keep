import Foundation

/// Speech recognizers and Siri write large numbers with digit grouping.
///
/// Examples are "100 000" (a space, or a non-breaking or narrow space in many locales), "100,000" or
/// "100.000". Read as is, the amount stops at the first separator ("100"). Money has at most two decimals,
/// so a separator followed by exactly three digits is grouping, and removing it gives the plain number
/// ("100000").
enum SpokenAmountText {
    // MARK: - Public Methods

    /// `text` with the separators between digit groups removed; everything else is unchanged.
    static func joiningDigitGroups(_ text: String) -> String {
        guard let regex = Constants.groupSeparator else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "")
    }

    // MARK: - Constants

    private enum Constants {
        /// A space-like, comma or dot separator between a digit and a group of exactly three digits.
        static let groupSeparator = try? NSRegularExpression(
            pattern: #"(?<=\d)[    .,](?=\d{3}(?!\d))"#
        )
    }
}
