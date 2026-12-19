import Foundation

/// One line of the Space's monthly budget plan: the expected income, a planned amount for a
/// category, or the amount for everything else. The plan is the set of all lines; the same plan
/// applies to every month.
///
/// Ids are deterministic (`BudgetLine.incomeId`, `BudgetLine.otherId`, the category id), so two
/// devices that set the same line offline write the same entity and the merge keeps one value.
public struct BudgetLine: Identifiable, Codable, Hashable, Sendable {
    /// What a line plans for. Stored as its raw value; never rename a case.
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case income
        case category
        case other
    }

    // MARK: - Public Variables

    public static let incomeId = "income"
    public static let otherId = "other"

    public let id: String
    public let kind: Kind
    /// Set for `.category` lines only.
    public let categoryId: String?
    public var amount: Amount
    /// The currency the amount was entered in.
    public var currencyCode: String

    // MARK: - Constructors

    public init(
        id: String,
        kind: Kind,
        categoryId: String?,
        amount: Amount,
        currencyCode: String
    ) {
        self.id = id
        self.kind = kind
        self.categoryId = categoryId
        self.amount = amount
        self.currencyCode = currencyCode
    }

    // MARK: - Public Methods

    /// The expected monthly income.
    public static func income(
        amount: Amount,
        currencyCode: String
    ) -> BudgetLine {
        BudgetLine(id: incomeId, kind: .income, categoryId: nil, amount: amount, currencyCode: currencyCode)
    }

    /// The amount for every expense outside the planned categories.
    public static func other(
        amount: Amount,
        currencyCode: String
    ) -> BudgetLine {
        BudgetLine(id: otherId, kind: .other, categoryId: nil, amount: amount, currencyCode: currencyCode)
    }

    /// A planned amount for `categoryId`; the line's id is the category id.
    public static func category(
        _ categoryId: String,
        amount: Amount,
        currencyCode: String
    ) -> BudgetLine {
        BudgetLine(id: categoryId, kind: .category, categoryId: categoryId, amount: amount, currencyCode: currencyCode)
    }
}
