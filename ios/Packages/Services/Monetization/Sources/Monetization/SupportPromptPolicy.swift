import Foundation

/// What `SupportPromptPolicy` decides from.
public struct SupportPromptFacts: Equatable {
    // MARK: - Public Variables

    /// Transactions added on this device (`appReviewTransactionsCreated`).
    public let transactionsAdded: Int
    /// When the count started (`supportCardCountingSince`); `nil` before the first transaction.
    public let countingSince: Date?
    public let hasDonated: Bool
    /// The card has been shown before (it shows only once).
    public let wasShown: Bool
    /// The system review prompt was asked for during this launch.
    public let reviewRequestedThisSession: Bool

    // MARK: - Constructors

    public init(
        transactionsAdded: Int,
        countingSince: Date?,
        hasDonated: Bool,
        wasShown: Bool,
        reviewRequestedThisSession: Bool
    ) {
        self.transactionsAdded = transactionsAdded
        self.countingSince = countingSince
        self.hasDonated = hasDonated
        self.wasShown = wasShown
        self.reviewRequestedThisSession = reviewRequestedThisSession
    }
}

/// Decides whether the one-time support card shows on Overview (ADR 0045).
///
/// It shows after 30 transactions added on this device and 14 days since the count started. It shows only
/// once, never after a donation, and never in a launch that asked for the system review prompt.
public struct SupportPromptPolicy {
    // MARK: - Constructors

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    // MARK: - Public Methods

    public func shouldShow(
        _ facts: SupportPromptFacts,
        now: Date
    ) -> Bool {
        guard !facts.hasDonated, !facts.wasShown, !facts.reviewRequestedThisSession,
              facts.transactionsAdded >= Constants.minimumTransactions,
              let since = facts.countingSince else {
            return false
        }
        let days = calendar.dateComponents([.day], from: since, to: now).day ?? 0
        return days >= Constants.minimumDays
    }

    // MARK: - Private Variables

    private let calendar: Calendar

    // MARK: - Constants

    private enum Constants {
        static let minimumTransactions = 30
        static let minimumDays = 14
    }
}
