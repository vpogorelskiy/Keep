import CoreDomain
import CoreUtilities
import Foundation

/// The language model's answer, still in the user's words. `resolved` is the only way out: it
/// maps names back to ids and drops anything that doesn't exist, so voice never invents an
/// account, a category or a tag.
struct VoiceLanguageModelOutput: Equatable {
    // MARK: - Public Variables

    var type: TransactionType?
    var amount: String?
    var toAmount: String?
    var accountName: String?
    var toAccountName: String?
    var categoryName: String?
    var daysAgo: Int?
    var tags: [String]

    // MARK: - Constructors

    init(
        type: TransactionType? = nil,
        amount: String? = nil,
        toAmount: String? = nil,
        accountName: String? = nil,
        toAccountName: String? = nil,
        categoryName: String? = nil,
        daysAgo: Int? = nil,
        tags: [String]
    ) {
        self.type = type
        self.amount = amount
        self.toAmount = toAmount
        self.accountName = accountName
        self.toAccountName = toAccountName
        self.categoryName = categoryName
        self.daysAgo = daysAgo
        self.tags = tags
    }

    // MARK: - Public Methods

    func resolved(
        transcript: String,
        context: VoiceInterpretationContext,
        calendar: Calendar = .app
    ) -> VoiceTransactionInterpretation {
        let spokenType = context.expectedType ?? type ?? .expense
        let category = spokenType == .transfer ? nil : matchedCategory(in: context.categories, preferring: spokenType)
        // Same rule as the regex parser: a matched category decides expense vs income, unless the
        // user already chose the type.
        let resolvedType = context.expectedType ?? category?.type.transactionType ?? spokenType
        let isTransfer = resolvedType == .transfer

        return VoiceTransactionInterpretation(
            type: resolvedType,
            amount: Self.parsedAmount(amount),
            toAmount: isTransfer ? Self.parsedAmount(toAmount) : nil,
            accountId: Self.account(named: accountName, in: context.accounts)?.id,
            toAccountId: isTransfer ? Self.account(named: toAccountName, in: context.accounts)?.id : nil,
            categoryId: category?.id,
            date: resolvedDate(now: context.now, calendar: calendar),
            tags: existingTags(in: context.tags),
            transcript: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            parser: .llm
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let maximumDaysAgo = 366
    }
}

// MARK: - Private Methods

private extension VoiceLanguageModelOutput {
    static func normalized(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func parsedAmount(_ text: String?) -> Amount? {
        guard let text else { return nil }
        let cleaned = SpokenAmountText.joiningDigitGroups(text.trimmingCharacters(in: .whitespacesAndNewlines))
            .replacingOccurrences(of: ",", with: ".")
        guard let amount = Amount(string: cleaned)?.magnitude, amount != .zero else { return nil }
        return amount
    }

    static func account(named name: String?, in accounts: [Account]) -> Account? {
        guard let name else { return nil }
        let wanted = normalized(name)
        return accounts.first { normalized($0.name) == wanted }
    }

    func matchedCategory(
        in categories: [SpendingCategory],
        preferring type: TransactionType
    ) -> SpendingCategory? {
        guard let categoryName else { return nil }
        let wanted = Self.normalized(categoryName)
        let matches = categories.filter { Self.normalized($0.name) == wanted }
        return matches.first { $0.type.transactionType == type } ?? matches.first
    }

    func resolvedDate(now: Date, calendar: Calendar) -> Date? {
        guard let daysAgo, daysAgo > 0, daysAgo <= Constants.maximumDaysAgo else { return nil }
        return calendar.date(byAdding: .day, value: -daysAgo, to: now)
    }

    func existingTags(in existing: [String]) -> [String] {
        let wanted = Set(tags.map(Self.normalized))
        return existing.filter { wanted.contains(Self.normalized($0)) }
    }
}
