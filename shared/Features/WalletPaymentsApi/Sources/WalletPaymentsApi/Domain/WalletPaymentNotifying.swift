import Foundation

/// Something the user has to finish in a payment's draft.
public enum WalletPaymentIssue: Hashable, Sendable, CaseIterable {
    /// The amount text couldn't be read: the draft has no amount; the note has the text as sent.
    case amountUnreadable
    /// No account to put it on (none exists, or the space file can't be read now).
    ///
    /// The draft has no account, and its amount is in the payment's currency.
    case noAccount
    /// The payment's currency differs from the account's and a rate is missing: the draft has no
    /// amount; the note has the amount as paid.
    case noRate
}

/// What the notification about a logged Apple Pay payment says. Texts are formatted for display;
/// `nil` leaves that part out.
public struct WalletPaymentNotice: Equatable, Sendable {
    // MARK: - Public Variables

    /// The draft that tapping the notification opens.
    public let draftId: String
    public let amount: String?
    public let merchant: String?
    public let category: String?
    public let account: String?
    /// What the user has to finish in the draft.
    public let issues: Set<WalletPaymentIssue>

    // MARK: - Constructors

    public init(
        draftId: String,
        amount: String?,
        merchant: String?,
        category: String?,
        account: String?,
        issues: Set<WalletPaymentIssue>
    ) {
        self.draftId = draftId
        self.amount = amount
        self.merchant = merchant
        self.category = category
        self.account = account
        self.issues = issues
    }
}

/// Tells the user an Apple Pay payment became a draft. Posts nothing while notifications
/// are off; the draft is saved either way.
@MainActor
public protocol WalletPaymentNotifying {
    func postPaymentSaved(_ notice: WalletPaymentNotice) async
}
