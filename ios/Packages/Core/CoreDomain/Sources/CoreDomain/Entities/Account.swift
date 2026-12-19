import Foundation

/// Represents a financial account (bank account, credit card, cash, etc.)
public struct Account: Identifiable, Codable, Hashable {
    // MARK: - Public Variables

    public let id: String
    public var name: String
    public var type: AccountType
    public var currencyCode: String
    public var initialBalance: Amount
    public var transactionsBalance: Amount
    public var isIncludedInTotal: Bool
    public var icon: String?
    public var color: String?
    public let createdAt: Date
    public var updatedAt: Date

    /// The actual account balance: the initial balance plus the accumulated effect of all transactions.
    public var totalBalance: Amount {
        initialBalance + transactionsBalance
    }

    // MARK: - Constructors

    public init(
        id: String = UUID().uuidString,
        name: String,
        type: AccountType,
        currencyCode: String,
        initialBalance: Amount = .zero,
        transactionsBalance: Amount = .zero,
        isIncludedInTotal: Bool = true,
        icon: String? = nil,
        color: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.currencyCode = currencyCode
        self.initialBalance = initialBalance
        self.transactionsBalance = transactionsBalance
        self.isIncludedInTotal = isIncludedInTotal
        self.icon = icon
        self.color = color
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
