import Analytics
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi
import WalletPaymentsApi

/// What a run did. Shortcuts isn't told: the intent answers every run with `.result()`, which shows
/// nothing (user, 2026-11-29; ADR 0046).
public enum WalletPaymentAnswer: Equatable, Sendable {
    /// The manual run while setting up (no values): recorded as the setup check, which the Apple Pay
    /// screen shows as a tick.
    case connected
    /// A payment became a draft; Keep's notification is the feedback: a dialog would show
    /// as a second banner.
    case saved
}

/// The draft couldn't be stored. The intent throws it, so Shortcuts shows its message as a
/// notification and the user can add the payment by hand.
public struct WalletPaymentNotSavedError: LocalizedError, Equatable {
    /// What Wallet sent, as in the draft's note: "<card>, <amount>, <merchant>".
    public let details: String

    public var errorDescription: String? {
        Strings.WalletPayments.notSaved(details)
    }
}

@MainActor
public protocol WalletPaymentRunnerDeps {
    var walletPaymentDraftBuilder: WalletPaymentDraftBuilder { get }
    var saveDraftUseCase: SaveDraftUseCase { get }
    var walletPaymentNotifier: any WalletPaymentNotifying { get }
    var applePaySetupStore: any ApplePaySetupStoring { get }
    var backgroundTaskExtender: any BackgroundTaskExtending { get }
    var analytics: any AnalyticsService { get }
}

/// One run of the Apple Pay intent (ADR 0046). The run Shortcuts makes when the user taps
/// the shortcut by hand has no values: it records the setup check and saves nothing. A payment
/// becomes a local draft (ADR 0037), saved before anything else, then the user is notified.
@MainActor
public final class WalletPaymentRunner {
    public typealias Deps = WalletPaymentRunnerDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        locale: Locale = .current
    ) {
        self.deps = deps
        self.locale = locale
    }

    // MARK: - Public Methods

    /// - Throws: `WalletPaymentNotSavedError` when the draft can't be stored.
    public func run(
        _ payment: WalletPayment,
        now: Date = Date()
    ) async throws -> WalletPaymentAnswer {
        guard !payment.isEmpty else {
            Logger.shared.info("\(Constants.logTag) Setup check: the shortcut ran by hand")
            deps.applePaySetupStore.record(.shortcutTested, at: now)
            deps.analytics.track(.walletPayment(outcome: .setupCheck))
            return .connected
        }
        // Started first, so a suspension while the draft is made or saved can't cut the run short.
        let endBackgroundTask = deps.backgroundTaskExtender.begin(name: Constants.backgroundTaskName)
        defer { endBackgroundTask() }

        let made = await deps.walletPaymentDraftBuilder.makeDraft(for: payment, now: now)
        do {
            try await deps.saveDraftUseCase.execute(draft: made.draft)
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't store the payment's draft: \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .create)
            deps.analytics.track(.walletPayment(outcome: .notSaved, converted: made.isConverted))
            throw WalletPaymentNotSavedError(details: made.details)
        }
        // A payment proves the shortcut runs, also when its manual test was missed.
        deps.applePaySetupStore.record(.shortcutTested, at: now)
        deps.applePaySetupStore.record(.firstPayment, at: now)
        if !made.issues.isEmpty {
            Logger.shared.info("\(Constants.logTag) Draft \(made.draft.id) saved to finish by hand: \(made.issues)")
        }
        deps.analytics.track(.walletPayment(outcome: outcome(of: made), converted: made.isConverted))
        await deps.walletPaymentNotifier.postPaymentSaved(notice(for: made))
        return .saved
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let locale: Locale

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[WalletPayment]"
        static let backgroundTaskName = "WalletPayment"
    }
}

// MARK: - Private Methods

private extension WalletPaymentRunner {
    func outcome(of made: WalletPaymentDraft) -> AnalyticsWalletPaymentOutcome {
        if made.issues.contains(.amountUnreadable) { return .amountUnreadable }
        if made.issues.contains(.noAccount) { return .noAccount }
        if made.issues.contains(.noRate) { return .noRate }
        return .saved
    }

    /// The amount in the account's currency; without an account, as paid; nothing when it's missing.
    func notice(for made: WalletPaymentDraft) -> WalletPaymentNotice {
        let transaction = made.draft.transaction
        let amount: String?
        if let account = made.account, transaction.fromAmount > .zero {
            amount = CurrencyFormatter.format(
                amount: transaction.fromAmount.decimal,
                currencyCode: account.currencyCode,
                locale: locale
            )
        } else if made.account == nil, let paid = made.paid {
            amount = CurrencyFormatter.format(amount: paid.amount.decimal, currencyCode: paid.currencyCode, locale: locale)
        } else {
            amount = nil
        }
        return WalletPaymentNotice(
            draftId: made.draft.id,
            amount: amount,
            merchant: made.draft.walletMerchant,
            category: made.category?.name,
            account: made.account?.name,
            issues: made.issues
        )
    }
}
