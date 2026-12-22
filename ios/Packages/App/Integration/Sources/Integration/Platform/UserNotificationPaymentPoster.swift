import CoreUtilities
import UserNotifications
import WalletPayments

/// Apple Pay payment notifications through `UNUserNotificationCenter`: posted at once, and tapping one opens
/// its draft (`DraftNotification`).
final class UserNotificationPaymentPoster: NotificationPosting {
    // MARK: - Constructors

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    static func content(for request: PaymentNotificationRequest) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = request.title
        content.body = request.body
        content.threadIdentifier = request.threadIdentifier
        content.userInfo = DraftNotification.userInfo(draftId: request.draftId)
        return content
    }

    func add(_ request: PaymentNotificationRequest) async throws {
        try await center.add(UNNotificationRequest(
            identifier: request.identifier,
            content: Self.content(for: request),
            trigger: nil
        ))
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter
}
