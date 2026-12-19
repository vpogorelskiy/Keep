import Assets
import CoreUtilities
import Foundation
import UserNotifications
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

/// Where payment notifications are posted: `UNUserNotificationCenter`, or a fake in tests.
public protocol NotificationPosting: Sendable {
    func add(_ request: UNNotificationRequest) async throws
}

extension UNUserNotificationCenter: NotificationPosting {}

/// `UNUserNotificationCenter`-backed payment notifications. Tapping one opens the draft
/// (`DraftNotification`). While notifications are off nothing is posted; the draft is saved anyway.
@MainActor
public final class UserNotificationWalletPaymentNotifier: WalletPaymentNotifying {
    // MARK: - Constructors

    public init(
        authorization: any NotificationAuthorizing,
        center: any NotificationPosting = UNUserNotificationCenter.current()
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
        let content = UNMutableNotificationContent()
        content.title = texts.title
        content.body = texts.body
        content.threadIdentifier = Constants.threadIdentifier
        content.userInfo = DraftNotification.userInfo(draftId: notice.draftId)
        do {
            try await center.add(UNNotificationRequest(identifier: notice.draftId, content: content, trigger: nil))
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
