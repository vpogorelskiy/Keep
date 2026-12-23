import CoreDomain
import CoreUtilities
import RecurringApi
import UserNotifications
import WalletPayments
import XCTest
@testable import Integration

/// The mapping of the app's notification requests to `UNNotificationContent`. The center itself needs an app
/// host, so only the content that goes to it is checked.
@MainActor
final class UserNotificationAdaptersTests: XCTestCase {
    func testPaymentNotification_CarriesItsTextsThreadAndTheDraftToOpen() {
        let request = PaymentNotificationRequest(
            draftId: "draft-1",
            title: "Payment saved",
            body: "RSD 580.00 · Lidl",
            threadIdentifier: "apple-pay-drafts"
        )

        let content = UserNotificationPaymentPoster.content(for: request)

        XCTAssertEqual(content.title, "Payment saved")
        XCTAssertEqual(content.body, "RSD 580.00 · Lidl")
        XCTAssertEqual(content.threadIdentifier, "apple-pay-drafts")
        XCTAssertEqual(DraftNotification.draftId(from: content.userInfo), "draft-1")
    }

    func testPaymentNotification_ReplacesTheDraftsEarlierOneAndFiresAtOnce() {
        let request = PaymentNotificationRequest(draftId: "draft-1", title: "t", body: "b", threadIdentifier: "x")

        let notification = UserNotificationPaymentPoster.notificationRequest(for: request)

        XCTAssertEqual(notification.identifier, "draft-1")
        XCTAssertNil(notification.trigger)
    }

    func testReminder_CarriesItsTextSoundThreadAndTheOccurrenceToOpen() throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 12, day: 24))
        let reference = RecurrenceReference(ruleId: "rule-1", occurrenceDay: day)
        let request = RecurringReminderRequest(
            reference: reference,
            body: "Rent is due",
            dateComponents: DateComponents(year: 2026, month: 12, day: 24, hour: 9, minute: 0),
            fireDate: Date(timeIntervalSince1970: 0)
        )

        let content = UserNotificationReminderCenter.content(for: request)

        XCTAssertEqual(content.body, "Rent is due")
        XCTAssertEqual(content.sound, .default)
        XCTAssertEqual(content.threadIdentifier, "recurring-reminders")
        XCTAssertEqual(content.userInfo[RecurringReminderNotification.ruleIdKey] as? String, "rule-1")
        XCTAssertEqual(content.userInfo[RecurringReminderNotification.occurrenceDayKey] as? String, day.stringValue)
    }

    func testReminder_FiresOnceAtItsCalendarTimeUnderItsIdentifier() throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 12, day: 24))
        let components = DateComponents(year: 2026, month: 12, day: 24, hour: 9, minute: 0)
        let request = RecurringReminderRequest(
            reference: RecurrenceReference(ruleId: "rule-1", occurrenceDay: day),
            body: "Rent is due",
            dateComponents: components,
            fireDate: Date(timeIntervalSince1970: 0)
        )

        let notification = UserNotificationReminderCenter.notificationRequest(for: request)

        let trigger = try XCTUnwrap(notification.trigger as? UNCalendarNotificationTrigger)
        XCTAssertFalse(trigger.repeats)
        XCTAssertEqual(trigger.dateComponents, components)
        XCTAssertEqual(notification.identifier, request.identifier)
    }
}
