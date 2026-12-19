import CoreDomain
import Foundation

/// Input of the developer "Add Transactions" screen's random section.
struct RandomTransactionsRequest: Equatable {
    var count: Int
    var minValue: Decimal
    var maxValue: Decimal
    var startDate: Date
    var endDate: Date
    /// Raw tags as typed; normalized by the generator.
    var tags: [String]
    /// Which kinds to create; each transaction gets one of them at random.
    var types: Set<TransactionType>
    /// When on, some incomes and expenses become split (group) transactions with 2 or more parts.
    var includeSplits = false

    /// Checks the input itself (not the store): count, value range, dates and types.
    func validate() throws {
        guard count >= 1 else { throw RandomTransactionsError.invalidCount }
        guard minValue >= 0, minValue <= maxValue else { throw RandomTransactionsError.invalidRange }
        guard startDate <= endDate else { throw RandomTransactionsError.invalidDates }
        guard !types.isEmpty else { throw RandomTransactionsError.noTypes }
        if includeSplits, !types.contains(.income), !types.contains(.expense) {
            throw RandomTransactionsError.splitsNeedIncomesOrExpenses
        }
    }
}

enum RandomTransactionsError: LocalizedError, Equatable {
    case invalidCount
    case invalidValues
    case invalidRange
    case invalidDates
    case noTypes
    case splitsNeedIncomesOrExpenses
    case noAccounts
    case notEnoughAccountsForTransfers
    case noExpenseCategories
    case noIncomeCategories

    var errorDescription: String? {
        switch self {
        case .invalidCount: return "Number of transactions must be at least 1"
        case .invalidValues: return "Min and max values must be numbers"
        case .invalidRange: return "Min value must not be greater than max value"
        case .invalidDates: return "Start date must not be after end date"
        case .noTypes: return "Select at least one transaction type: Incomes, Expenses or Transfers"
        case .splitsNeedIncomesOrExpenses: return "Split transactions need Incomes or Expenses switched on"
        case .noAccounts: return "No accounts. Create an account first, or load a fixture"
        case .notEnoughAccountsForTransfers: return "Transfers need at least 2 accounts"
        case .noExpenseCategories: return "No expense categories. Create one first, or load a fixture"
        case .noIncomeCategories: return "No income categories. Create one first, or load a fixture"
        }
    }
}

protocol RandomTransactionsGenerating {
    /// Creates the transactions and returns how many were added (a split counts once).
    func generate(_ request: RandomTransactionsRequest) async throws -> Int
}

/// Creates random incomes, expenses and transfers in existing accounts and categories, for manual
/// debugging (developer "Add Transactions" screen).
final class RandomTransactionsGenerator: RandomTransactionsGenerating {
    // MARK: - Constructors

    init(
        accountRepository: AccountRepository,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        tagRepository: TagRepository,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.accountRepository = accountRepository
        self.categoryRepository = categoryRepository
        self.transactionRepository = transactionRepository
        self.tagRepository = tagRepository
        self.calendar = calendar
        self.now = now
    }

    // MARK: - Public Methods

    func generate(_ request: RandomTransactionsRequest) async throws -> Int {
        try request.validate()
        let accounts = try await accountRepository.getAccounts()
        let categories = try await categoryRepository.getCategories()
        var generator = SystemRandomNumberGenerator()
        let transactions = try Self.makeTransactions(
            request: request,
            accounts: accounts,
            categories: categories,
            now: now(),
            calendar: calendar,
            using: &generator
        )
        try await transactionRepository.performBatch(transactions.map { .create($0) })
        for tag in Set(transactions.flatMap(\.tags)) {
            try await tagRepository.addTag(tag)
        }
        return SplitCounting.listRows(transactions)
    }

    /// Builds the transactions without storing them: `request.count` list rows, where a split is one
    /// row made of several parts. Each one gets a random type from `request.types`, random account(s),
    /// a category of the matching type (none for transfers), an amount in `minValue...maxValue`
    /// (2 decimals, never zero) and a time between the start of `startDate` and the end of
    /// `endDate` (but not after `now`). About half get 1–2 of the tags.
    ///
    /// With `includeSplits`, about a third of the incomes and expenses become splits shaped like the
    /// split form saves them: 2–4 parts sharing a new `groupId`, the type, account, date and tags,
    /// each with its own category and amount (ADR 0067).
    static func makeTransactions<G: RandomNumberGenerator>(
        request: RandomTransactionsRequest,
        accounts: [Account],
        categories: [SpendingCategory],
        now: Date,
        calendar: Calendar,
        using generator: inout G
    ) throws -> [Transaction] {
        try request.validate()
        guard !accounts.isEmpty else { throw RandomTransactionsError.noAccounts }
        let expenseCategories = categories.filter { $0.type == .expense }
        let incomeCategories = categories.filter { $0.type == .income }
        if request.types.contains(.expense), expenseCategories.isEmpty {
            throw RandomTransactionsError.noExpenseCategories
        }
        if request.types.contains(.income), incomeCategories.isEmpty {
            throw RandomTransactionsError.noIncomeCategories
        }
        if request.types.contains(.transfer), accounts.count < Constants.minimumTransferAccounts {
            throw RandomTransactionsError.notEnoughAccountsForTransfers
        }

        // Fixed order, so a seeded generator gives the same result every time.
        let types = TransactionType.allCases.filter(request.types.contains)
        let minCents = cents(request.minValue)
        let maxCents = cents(request.maxValue)
        let lowerDate = calendar.startOfDay(for: request.startDate)
        let endOfEndDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: request.endDate))?
            .addingTimeInterval(-1) ?? request.endDate
        let upperDate = max(lowerDate, min(endOfEndDay, now))
        let span = upperDate.timeIntervalSince(lowerDate)
        let tags = DataFixture.normalizedTags(request.tags)

        func randomAmount() -> Amount {
            let amountCents = max(Int64.random(in: minCents...maxCents, using: &generator), Constants.minimumCents)
            return Amount(Decimal(amountCents) / Constants.centsPerUnit)
        }

        return (0..<request.count).flatMap { _ -> [Transaction] in
            let type = types.randomElement(using: &generator)!
            let date = lowerDate.addingTimeInterval(span > 0 ? Double.random(in: 0...span, using: &generator) : 0)
            let tags = randomTags(from: tags, using: &generator)
            if request.includeSplits, type != .transfer,
               Double.random(in: 0..<1, using: &generator) < Constants.splitProbability {
                let categories = type == .income ? incomeCategories : expenseCategories
                let partCount = Int.random(in: Constants.minSplitParts...Constants.maxSplitParts, using: &generator)
                return makeSplit(
                    type: type,
                    accountId: accounts.randomElement(using: &generator)!.id,
                    partAmounts: (0..<partCount).map { _ in randomAmount() },
                    partCategoryIds: (0..<partCount).map { _ in categories.randomElement(using: &generator)!.id },
                    date: date,
                    tags: tags
                )
            }
            let amount = randomAmount()
            var transaction = Transaction(
                type: type,
                fromAmount: .zero,
                fromAccountId: "",
                date: date,
                tags: tags,
                createdAt: date,
                updatedAt: date
            )
            switch type {
            case .expense:
                transaction.fromAmount = amount
                transaction.fromAccountId = accounts.randomElement(using: &generator)!.id
                transaction.categoryId = expenseCategories.randomElement(using: &generator)!.id
            case .income:
                transaction.toAmount = amount
                transaction.toAccountId = accounts.randomElement(using: &generator)!.id
                transaction.categoryId = incomeCategories.randomElement(using: &generator)!.id
            case .transfer:
                let pair = accounts.shuffled(using: &generator).prefix(Constants.minimumTransferAccounts)
                transaction.fromAmount = amount
                // Same amount on both sides: good enough for debugging, even across currencies.
                transaction.toAmount = amount
                transaction.fromAccountId = pair.first!.id
                transaction.toAccountId = pair.last!.id
            }
            return [transaction]
        }
    }

    /// The parts of a split, in the shape the split form saves (ADR 0067).
    static func makeSplit(
        type: TransactionType,
        accountId: String,
        partAmounts: [Amount],
        partCategoryIds: [String],
        date: Date,
        tags: [String]
    ) -> [Transaction] {
        let groupId = UUID().uuidString
        let isIncome = type == .income
        let parts = zip(partAmounts, partCategoryIds).map { amount, categoryId in
            Transaction(
                type: type,
                fromAmount: isIncome ? .zero : amount,
                toAmount: isIncome ? amount : .zero,
                fromAccountId: isIncome ? "" : accountId,
                toAccountId: isIncome ? accountId : "",
                categoryId: categoryId,
                date: date,
                tags: tags,
                groupId: groupId,
                createdAt: date,
                updatedAt: date
            )
        }
        return parts
    }

    // MARK: - Private Variables

    private let accountRepository: AccountRepository
    private let categoryRepository: CategoryRepository
    private let transactionRepository: TransactionRepository
    private let tagRepository: TagRepository
    private let calendar: Calendar
    private let now: () -> Date

    private enum Constants {
        static let centsPerUnit: Decimal = 100
        /// A zero amount fails transaction validation, so the smallest amount is one cent.
        static let minimumCents: Int64 = 1
        static let minimumTransferAccounts = 2
        static let splitProbability = 1.0 / 3
        static let minSplitParts = 2
        static let maxSplitParts = 4
        static let taggedProbability = 0.5
        static let maxTagsPerTransaction = 2
    }
}

// MARK: - Private Methods

private extension RandomTransactionsGenerator {
    static func cents(_ value: Decimal) -> Int64 {
        var scaled = value * Constants.centsPerUnit
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        return NSDecimalNumber(decimal: rounded).int64Value
    }

    static func randomTags<G: RandomNumberGenerator>(from tags: [String], using generator: inout G) -> [String] {
        guard !tags.isEmpty, Double.random(in: 0..<1, using: &generator) < Constants.taggedProbability else {
            return []
        }
        let count = Int.random(in: 1...min(Constants.maxTagsPerTransaction, tags.count), using: &generator)
        return Array(tags.shuffled(using: &generator).prefix(count))
    }
}
