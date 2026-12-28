import Analytics
import CoreUtilities
import Foundation
import MonetizationApi
import Observation

@MainActor
public protocol SupportCardViewModelDeps {
    var userDefaults: UserDefaultsStorageProtocol { get }
    var donationService: any DonationService { get }
    var analytics: any AnalyticsService { get }
    var hasRequestedReviewThisSession: Bool { get }
}

/// The one-time support card on Overview. One instance per launch (Integration's container), so a card that
/// showed stays on screen for the rest of the session even though it's recorded as shown at once.
@MainActor
@Observable
public final class SupportCardViewModel {
    public typealias Deps = SupportCardViewModelDeps

    // MARK: - Public Variables

    public private(set) var isVisible = false

    // MARK: - Constructors

    public init(
        deps: Deps,
        policy: SupportPromptPolicy = SupportPromptPolicy(),
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.userDefaults = deps.userDefaults
        self.policy = policy
        self.now = now
    }

    // MARK: - Public Methods

    /// Called whenever Overview appears. Starts the 14-day count at the first transaction it sees, and shows
    /// the card once the policy agrees. "Shown" is written right away, so the card never comes back.
    /// A build with tips off only counts: the card shows once a later version turns tips on (ADR 0045).
    public func evaluate() {
        guard !isVisible else { return }
        let count = userDefaults.appReviewTransactionsCreated
        if count > 0, userDefaults.supportCardCountingSince == nil {
            userDefaults.supportCardCountingSince = now()
        }
        guard deps.donationService.isAvailable else { return }
        let facts = SupportPromptFacts(
            transactionsAdded: count,
            countingSince: userDefaults.supportCardCountingSince,
            hasDonated: deps.donationService.hasDonated,
            wasShown: userDefaults.supportCardShown,
            reviewRequestedThisSession: deps.hasRequestedReviewThisSession
        )
        guard policy.shouldShow(facts, now: now()) else { return }
        userDefaults.supportCardShown = true
        isVisible = true
        deps.analytics.track(.supportCardShown)
    }

    /// The × on the card: gone for good.
    public func dismiss() {
        guard isVisible else { return }
        isVisible = false
        deps.analytics.track(.supportCardDismissed)
    }

    /// The donation sheet opened from the card closed: a donation hides the card; otherwise it stays.
    public func donationSheetClosed() {
        if deps.donationService.hasDonated {
            isVisible = false
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var userDefaults: UserDefaultsStorageProtocol
    private let policy: SupportPromptPolicy
    private let now: () -> Date
}
