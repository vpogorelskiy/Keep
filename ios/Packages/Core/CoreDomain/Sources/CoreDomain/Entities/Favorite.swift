import Foundation

/// A saved transaction prefill for quick transaction creation.
public struct Favorite: Identifiable, Codable, Hashable {
    // MARK: - Public Variables

    public let id: String
    public var type: TransactionType
    public var amount: Amount?
    public var accountId: String
    public var toAccountId: String?
    /// `nil` for transfers, which have no category.
    public var categoryId: String?
    public var description: String?
    public var color: String?
    public var tags: [String]
    public var order: Int
    public let createdAt: Date
    public var updatedAt: Date

    // MARK: - Constructors

    public init(
        id: String = UUID().uuidString,
        type: TransactionType = .expense,
        amount: Amount? = nil,
        accountId: String,
        toAccountId: String? = nil,
        categoryId: String? = nil,
        description: String? = nil,
        color: String? = nil,
        tags: [String] = [],
        order: Int = 0,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.accountId = accountId
        self.toAccountId = toAccountId
        self.categoryId = categoryId
        self.description = description
        self.color = color
        self.tags = tags
        self.order = order
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // MARK: - Codable

    private enum CodingKeys: String, CodingKey {
        case id, type, amount, accountId, toAccountId, categoryId, description, color, tags, order, createdAt, updatedAt
    }

    /// A missing category is encoded as `""` so synced documents stay readable by app versions
    /// that still decode `categoryId` as a non-optional string.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(TransactionType.self, forKey: .type)
        amount = try container.decodeIfPresent(Amount.self, forKey: .amount)
        accountId = try container.decode(String.self, forKey: .accountId)
        toAccountId = try container.decodeIfPresent(String.self, forKey: .toAccountId)
        let storedCategoryId = try container.decodeIfPresent(String.self, forKey: .categoryId) ?? ""
        categoryId = storedCategoryId.isEmpty ? nil : storedCategoryId
        description = try container.decodeIfPresent(String.self, forKey: .description)
        color = try container.decodeIfPresent(String.self, forKey: .color)
        tags = try container.decode([String].self, forKey: .tags)
        order = try container.decode(Int.self, forKey: .order)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(amount, forKey: .amount)
        try container.encode(accountId, forKey: .accountId)
        try container.encodeIfPresent(toAccountId, forKey: .toAccountId)
        try container.encode(categoryId ?? "", forKey: .categoryId)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encodeIfPresent(color, forKey: .color)
        try container.encode(tags, forKey: .tags)
        try container.encode(order, forKey: .order)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

// MARK: - Transaction Prefill

public extension Favorite {
    /// The key `FavoriteSeeder` groups old transactions by: the trimmed, lowercased description, or nil
    /// when it is empty.
    static func descriptionKey(_ description: String?) -> String? {
        let key = (description ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        return key.isEmpty ? nil : key
    }

    /// A new favorite prefilled from `transaction` and named after its description, or nil when it can't
    /// be one (a draft, no description or no account). Only `FavoriteSeeder` uses it, for transactions
    /// saved before ADR 0066; the form names favorites itself (`init(transaction:name:order:)`).
    init?(transaction: Transaction, order: Int) {
        guard Self.descriptionKey(transaction.description) != nil else { return nil }
        let description = transaction.description?.trimmingCharacters(in: .whitespaces) ?? ""
        self.init(transaction: transaction, name: description, order: order)
    }

    /// A new favorite called `name`, prefilled from `transaction`, or nil when it can't be one
    /// (a draft, an empty name or no account). The transaction's description isn't read (ADR 0066).
    init?(
        transaction: Transaction,
        name: String,
        order: Int
    ) {
        let name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return nil }
        self.init(accountId: "", description: name, order: order, createdAt: transaction.createdAt)
        guard applyPrefill(from: transaction) else { return nil }
    }

    /// Copies the prefill fields of `transaction` when it has a description, keeping the id, description,
    /// color and order. Only for `FavoriteSeeder` (see `init(transaction:order:)`).
    /// - Returns: false, leaving the favorite unchanged, when `transaction` can't prefill one
    ///   (a draft, no description or no account).
    @discardableResult
    mutating func apply(_ transaction: Transaction) -> Bool {
        guard Self.descriptionKey(transaction.description) != nil else { return false }
        return applyPrefill(from: transaction)
    }

    /// Copies the prefill fields of `transaction`: type, amount (0 = no amount), accounts, category and
    /// tags. The id, name (`description`), color and order stay.
    /// - Returns: false, leaving the favorite unchanged, when `transaction` can't prefill one
    ///   (a draft or no account).
    @discardableResult
    mutating func applyPrefill(from transaction: Transaction) -> Bool {
        guard !transaction.isDraft else { return false }

        // Favorites store a single amount and account; income keeps both in the `to` fields.
        let isIncome = transaction.type == .income
        let amount = isIncome ? transaction.toAmount : transaction.fromAmount
        let accountId = isIncome ? transaction.toAccountId : transaction.fromAccountId
        guard !accountId.isEmpty else { return false }

        type = transaction.type
        self.amount = amount > 0 ? amount : nil
        self.accountId = accountId
        toAccountId = transaction.type == .transfer && !transaction.toAccountId.isEmpty
            ? transaction.toAccountId
            : nil
        categoryId = transaction.categoryId
        tags = transaction.tags
        updatedAt = transaction.updatedAt
        return true
    }
}
