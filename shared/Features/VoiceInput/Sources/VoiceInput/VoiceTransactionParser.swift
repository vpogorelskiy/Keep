import Assets
import CoreDomain
import CoreUtilities
import Foundation

/// Parses recognized voice text into transaction type, account, category, amount, and description.
public enum VoiceTransactionParser {

    public struct ParseResult {
        /// Matched account IDs in order of appearance in text (first = from, second = to for transfers).
        public let accountIds: [String]
        public let categoryId: String?
        /// Parsed amounts in order (first = from/source, second = to/destination for multi-currency transfers).
        public let amounts: [Amount]
        public let description: String
        public let transactionType: TransactionType

        public init(
            transactionType: TransactionType,
            accountIds: [String],
            categoryId: String?,
            amounts: [Amount],
            description: String
        ) {
            self.transactionType = transactionType
            self.accountIds = accountIds
            self.categoryId = categoryId
            self.amounts = amounts
            self.description = description
        }

        /// First account (from account); nil if none.
        public var accountId: String? { accountIds.first }

        /// Second account (to account for transfers); nil if none.
        public var toAccountId: String? { accountIds.count > 1 ? accountIds[1] : nil }

        /// First amount; nil if none.
        public var amount: Amount? { amounts.first }

        /// Second amount (to amount for different-currency transfers); nil if none.
        public var toAmount: Amount? { amounts.count > 1 ? amounts[1] : nil }
    }

    /// Parses voice text with dynamic account and category lists (match by name).
    ///
    /// - Parameters:
    ///   - text: The raw transcript from the speech recognizer.
    ///   - accounts: Available accounts to match against.
    ///   - categories: Available categories to match against.
    ///   - locale: The recognition locale used to select the correct NLP keyword set.
    ///             Defaults to `Locale.app`.
    public static func parse(
        text: String,
        accounts: [Account],
        categories: [SpendingCategory],
        locale: Locale = .app
    ) -> ParseResult {
        let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)

        let keywordType = parseTransactionType(from: lower, locale: locale)
        // "100 000" is one amount, not 100 and 0.
        let amounts = parseAmounts(from: SpokenAmountText.joiningDigitGroups(lower), locale: locale)
        let accountIds = matchAccountIds(from: lower, accounts: accounts)
        let categoryId = matchCategoryId(from: lower, categories: categories)

        // Category type takes priority: if a category was matched, derive the transaction
        // type from it regardless of what keywords suggested. Only fall back to keyword-based
        // type when no category is found.
        let transactionType: TransactionType
        if let categoryId, let category = categories.first(where: { $0.id == categoryId }) {
            transactionType = category.type.transactionType
        } else {
            transactionType = keywordType
        }

        return ParseResult(
            transactionType: transactionType,
            accountIds: accountIds,
            categoryId: categoryId,
            amounts: amounts,
            description: text.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    // MARK: - Locale-aware keyword loading

    /// Loads a space-separated keyword string for the given key from this module's bundle.
    ///
    /// Overriding the bundle's language with `locale` so the correct translation is returned regardless of
    /// the current UI language.
    private static func keywords(forKey key: String, locale: Locale) -> [String] {
        let bundle = localizedBundle(for: locale)
        let raw = NSLocalizedString(key, bundle: bundle, comment: "")
        return raw.split(separator: " ").map(String.init)
    }

    /// Resolves a Bundle for the given locale from this module's resources.
    ///
    /// `Bundle.module` is the SwiftPM bundle for the `VoiceInput` module where
    /// `Localizable.xcstrings` (including voice keyword translations) lives.
    private static func localizedBundle(for locale: Locale) -> Bundle {
        let assetBundle = Bundle.module
        let language = locale.language
        let code = language.languageCode?.identifier ?? ""
        // "sr_Latn_RS" has no folder of its own: the catalog's is "sr-Latn", and plain "sr" would be Cyrillic.
        let withScript = language.script.map { "\(code)-\($0.identifier)" } ?? ""
        let candidates: [String] = [
            locale.identifier,
            withScript,
            code
        ]
        for candidate in candidates where !candidate.isEmpty {
            // Asked for by its table: Android can't look up the folder itself, which is an asset there without a file path.
            if let table = assetBundle.url(
                forResource: "Localizable",
                withExtension: "strings",
                subdirectory: nil,
                localization: candidate
            ), let bundle = Bundle(url: table.deletingLastPathComponent()) {
                return bundle
            }
        }
        return assetBundle
    }

    // MARK: - Amounts (supports multiple for transfers / different currencies)

    private static func parseAmounts(from lower: String, locale: Locale) -> [Amount] {
        let pattern = #"(\d+(?:[.,]\d{1,2})?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let negativeKeywords = keywords(forKey: "voiceInput.keywords.negativeAmount", locale: locale)
        let range = NSRange(lower.startIndex..., in: lower)
        let matches = regex.matches(in: lower, range: range)
        return matches.compactMap { match -> Amount? in
            guard let range = Range(match.range(at: 1), in: lower) else { return nil }
            var amountStr = String(lower[range]).replacingOccurrences(of: ",", with: ".")
            let beforeMatch = String(lower[..<range.lowerBound])
            if negativeKeywords.contains(where: { beforeMatch.contains($0) }) {
                amountStr = "-" + amountStr
            }
            return Amount(string: amountStr)
        }
    }

    // MARK: - Transaction type

    private static func parseTransactionType(from lower: String, locale: Locale) -> TransactionType {
        let transferKeywords = keywords(forKey: "voiceInput.keywords.transfer", locale: locale)
        let incomeKeywords = keywords(forKey: "voiceInput.keywords.income", locale: locale)
        let expenseKeywords = keywords(forKey: "voiceInput.keywords.expense", locale: locale)

        for w in transferKeywords where lower.contains(w) { return .transfer }
        for w in incomeKeywords where lower.contains(w) { return .income }
        for w in expenseKeywords where lower.contains(w) { return .expense }

        return .expense
    }

    // MARK: - Accounts by name (ordered by first occurrence in text; supports two for transfers)

    private static func matchAccountIds(from lower: String, accounts: [Account]) -> [String] {
        var results: [(position: Int, accountId: String)] = []
        for account in accounts {
            let nameLower = account.name.lowercased()
            if let range = lower.range(of: nameLower) {
                let pos = lower.distance(from: lower.startIndex, to: range.lowerBound)
                results.append((pos, account.id))
            } else {
                var earliest = Int.max
                for word in nameLower.split(separator: " ") where word.count > 2 {
                    if let range = lower.range(of: word) {
                        let pos = lower.distance(from: lower.startIndex, to: range.lowerBound)
                        if pos < earliest { earliest = pos }
                    }
                }
                if earliest != Int.max { results.append((earliest, account.id)) }
            }
        }
        var seen = Set<String>()
        return results
            .sorted { $0.position < $1.position }
            .compactMap { seen.insert($0.accountId).inserted ? $0.accountId : nil }
    }

    // MARK: - Category by name

    private static func matchCategoryId(from lower: String, categories: [SpendingCategory]) -> String? {
        for category in categories {
            let nameLower = category.name.lowercased()
            if lower.contains(nameLower) || nameLower.contains(lower) {
                return category.id
            }
            if nameLower.split(separator: " ").contains(where: { lower.contains($0) && $0.count > 2 }) {
                return category.id
            }
        }
        return nil
    }

    // MARK: - Tags

    /// The existing tags named in `text`, as whole words. Voice never creates a tag.
    public static func matchedTags(in text: String, tags: [String]) -> [String] {
        tags.filter { tag in
            guard !tag.isEmpty else { return false }
            let pattern = #"(?<![\p{L}\p{N}])"# + NSRegularExpression.escapedPattern(for: tag) + #"(?![\p{L}\p{N}])"#
            return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }
}
