import CoreDomain

/// Values the user gave Siri as intent parameters; each one wins over what was understood.
public struct VoiceEntryOverrides: Codable, Equatable, Sendable {
    public var amount: Amount?
    public var categoryName: String?
    public var accountName: String?
    /// Destination account (transfer only); matched against loaded accounts like ``accountName``.
    public var toAccountName: String?
    /// Amount credited on the destination account (transfer only; cross-currency). Overrides parsed second amount.
    public var toAmount: Amount?
    public var transactionType: TransactionType?

    public init(
        amount: Amount? = nil,
        toAmount: Amount? = nil,
        categoryName: String? = nil,
        accountName: String? = nil,
        toAccountName: String? = nil,
        transactionType: TransactionType? = nil
    ) {
        self.amount = amount
        self.toAmount = toAmount
        self.categoryName = categoryName
        self.accountName = accountName
        self.toAccountName = toAccountName
        self.transactionType = transactionType
    }
}
