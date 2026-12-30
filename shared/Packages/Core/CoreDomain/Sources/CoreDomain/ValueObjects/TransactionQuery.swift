import Foundation

/// A filtered, ordered read of transactions: newest first (`date`, then `id`, both descending),
/// optionally one page at a time.
public struct TransactionQuery: Sendable, Equatable {
    // MARK: - Public Variables

    /// Combined with AND (see `TransactionPredicate`).
    public var predicates: [TransactionPredicate]
    /// Continues after this row; nil starts with the newest.
    public var after: TransactionCursor?
    /// Rows per page; nil reads everything that matches.
    public var limit: Int?
    /// With a limit: also returns the rest of the last row's day in this calendar, so a list's day
    /// sections and their totals are complete. Nil cuts the page at `limit` exactly.
    public var completingDayIn: Calendar?

    // MARK: - Constructors

    public init(
        predicates: [TransactionPredicate] = [],
        after: TransactionCursor? = nil,
        limit: Int? = nil,
        completingDayIn calendar: Calendar? = nil
    ) {
        self.predicates = predicates
        self.after = after
        self.limit = limit
        self.completingDayIn = calendar
    }
}

/// A position in the newest-first order: rows after it are older, or as old with a smaller id.
///
/// Rows inserted above it never shift the pages that follow it.
public struct TransactionCursor: Sendable, Hashable {
    // MARK: - Public Variables

    public let date: Date
    public let id: String

    // MARK: - Constructors

    public init(
        date: Date,
        id: String
    ) {
        self.date = date
        self.id = id
    }

    public init(_ transaction: Transaction) {
        self.init(date: transaction.date, id: transaction.id)
    }
}

/// One page of a `TransactionQuery`.
public struct TransactionPage: Sendable, Equatable {
    // MARK: - Public Variables

    public let transactions: [Transaction]
    /// Where the next page starts; nil when this page is the last.
    public let next: TransactionCursor?

    // MARK: - Constructors

    public init(
        transactions: [Transaction],
        next: TransactionCursor?
    ) {
        self.transactions = transactions
        self.next = next
    }
}

/// The count and money totals of everything a query matches, independent of paging.
///
/// Incomes add to `income` and expenses to `expense` in their account's currency. Transfers are
/// counted but only add to the totals when seen from one account (`relativeTo`): leaving it is an
/// expense, arriving is an income. Amounts are positive; conversion to one currency is the caller's,
/// because exchange rates are device settings (ADR 0029).
public struct TransactionSummary: Sendable, Equatable {
    // MARK: - Public Variables

    public let count: Int
    /// One entry per currency, sorted by code; a nil code means the account no longer exists.
    public let totals: [CurrencyTotals]

    public static let empty = TransactionSummary(count: 0, totals: [])

    /// The income and expense of one currency.
    ///
    /// `currencyCode` is `nil` for transactions without a known currency.
    public struct CurrencyTotals: Sendable, Equatable {
        public let currencyCode: String?
        public let income: Amount
        public let expense: Amount

        public init(
            currencyCode: String?,
            income: Amount,
            expense: Amount
        ) {
            self.currencyCode = currencyCode
            self.income = income
            self.expense = expense
        }
    }

    // MARK: - Constructors

    public init(
        count: Int,
        totals: [CurrencyTotals]
    ) {
        self.count = count
        self.totals = totals
    }
}

/// Income and expense of one category in one account, for what a query matches.
///
/// An income adds to its receiving account, an expense to its paying one; transfers add nothing. Amounts
/// are positive, in the account's currency; conversion is the caller's (ADR 0029). Totals per account
/// rather than per currency let the caller convert each by its account, the way a single transaction is.
public struct CategoryTotals: Sendable, Equatable {
    // MARK: - Public Variables

    /// Nil for transactions without a category.
    public let categoryId: String?
    /// The account the money came into or went out of (it may no longer exist).
    public let accountId: String
    public let income: Amount
    public let expense: Amount

    // MARK: - Constructors

    public init(
        categoryId: String?,
        accountId: String,
        income: Amount,
        expense: Amount
    ) {
        self.categoryId = categoryId
        self.accountId = accountId
        self.income = income
        self.expense = expense
    }

    // MARK: - Public Methods

    /// The order every implementation returns: by category id (no category first), then account id.
    public static func isOrdered(_ lhs: CategoryTotals, before rhs: CategoryTotals) -> Bool {
        let lhsKey = (lhs.categoryId == nil ? 0 : 1, lhs.categoryId ?? "", lhs.accountId)
        let rhsKey = (rhs.categoryId == nil ? 0 : 1, rhs.categoryId ?? "", rhs.accountId)
        return lhsKey < rhsKey
    }
}
