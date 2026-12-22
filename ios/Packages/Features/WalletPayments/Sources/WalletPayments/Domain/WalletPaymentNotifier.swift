import Assets
import CoreUtilities
import Foundation
import WalletPaymentsApi

/// The texts of a payment's notification (`WalletPaymentNotice`).
public struct WalletPaymentNotificationContent: Equatable, Sendable {
    // MARK: - Public Variables

    public let title: String
    /// "<amount> · <merchant> · <category> · <account>" (what's known), then one line per problem to
    /// finish in the draft.
    public let body: String

    // MARK: - Constructors

    public init(notice: WalletPaymentNotice) {
        title = Strings.WalletPayments.notificationTitle
        let summary = [notice.amount, notice.merchant, notice.category, notice.account]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: Constants.separator)
        let problems = WalletPaymentIssue.allCases
            .filter(notice.issues.contains)
            .map(Self.text(for:))
        body = ([summary] + problems).filter { !$0.isEmpty }.joined(separator: "\n")
    }

    // MARK: - Constants

    private enum Constants {
        static let separator = " · "
    }
}

// MARK: - Private Methods

private extension WalletPaymentNotificationContent {
    static func text(for issue: WalletPaymentIssue) -> String {
        switch issue {
        case .amountUnreadable: Strings.WalletPayments.notificationAmountUnreadable
        case .noAccount: Strings.WalletPayments.notificationNoAccount
        case .noRate: Strings.WalletPayments.notificationNoRate
        }
    }
}

/// One notification about a saved payment, shown at once. Tapping it opens the draft (`DraftNotification`).
public struct PaymentNotificationRequest: Equatable, Sendable {
    // MARK: - Public Variables

    /// The draft's id, so a newer notification for the same draft replaces the older.
    public let identifier: String
    public let title: String
    public let body: String
    public let threadIdentifier: String
    /// The draft that tapping the notification opens.
    public let draftId: String

    // MARK: - Constructors

    public init(
        identifier: String,
        title: String,
        body: String,
        threadIdentifier: String,
        draftId: String
    ) {
        self.identifier = identifier
        self.title = title
        self.body = body
        self.threadIdentifier = threadIdentifier
        self.draftId = draftId
    }
}

/// Where payment notifications are posted: the platform's notification center, or a fake in tests.
public protocol NotificationPosting: Sendable {
    /// Posts `request` now. Throws when the platform refuses it.
    func add(_ request: PaymentNotificationRequest) async throws
}

/// Payment notifications for saved Apple Pay drafts. While notifications are off nothing is posted; the draft
/// is saved anyway.
@MainActor
public final class WalletPaymentNotifier: WalletPaymentNotifying {
    // MARK: - Constructors

    public init(
        authorization: any NotificationAuthorizing,
        center: any NotificationPosting
    ) {
        self.authorization = authorization
        self.center = center
    }

    // MARK: - Public Methods

    public func postPaymentSaved(_ notice: WalletPaymentNotice) async {
        guard await authorization.permission().canDeliver else {
            Logger.shared.info("\(Constants.logTag) Notifications are off; draft \(notice.draftId) saved without one")
            return
        }
        let texts = WalletPaymentNotificationContent(notice: notice)
        let request = PaymentNotificationRequest(
            identifier: notice.draftId,
            title: texts.title,
            body: texts.body,
            threadIdentifier: Constants.threadIdentifier,
            draftId: notice.draftId
        )
        do {
            try await center.add(request)
        } catch {
            Logger.shared.error("\(Constants.logTag) Posting failed: \(error)")
        }
    }

// MARK: - Private Variables

    private let authorization: any NotificationAuthorizing
    private let center: any NotificationPosting

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[WalletPaymentNotifier]"
        static let threadIdentifier = "apple-pay-drafts"
    }
}

/// Posts nothing (UI tests, previews, unit tests).
@MainActor
public final class SilentWalletPaymentNotifier: WalletPaymentNotifying {
    public init() {}

    public func postPaymentSaved(_ notice: WalletPaymentNotice) async {}
}
