import CoreUtilities
import ReminderAlarms
import XCTest

@MainActor
final class AndroidNotificationAuthorizationTests: XCTestCase {
    func testPermission_followsAndroidsAnswer() async {
        await assertPermission(.notDetermined, isGranted: false, isTurnedOff: true, wasAsked: false)
        await assertPermission(.denied, isGranted: false, isTurnedOff: true, wasAsked: true)
        await assertPermission(.allowed, isGranted: true, isTurnedOff: false, wasAsked: true)
        // Before Android 13 there is no prompt.
        await assertPermission(.allowed, isGranted: true, isTurnedOff: false, wasAsked: false)
        // The app's switch or the reminders' channel in Android's settings.
        await assertPermission(.denied, isGranted: true, isTurnedOff: true, wasAsked: true)
    }

    func testRequest_asksOnlyUntilTheUserAnswered() async {
        let service = FakeNotificationPermissionService()
        let sut = AndroidNotificationAuthorization(service: service)
        // The prompt couldn't be shown: it is asked for again.
        await sut.requestFullPermissionIfNeeded()
        let afterNoPrompt = await sut.permission()
        XCTAssertEqual(afterNoPrompt, .notDetermined)

        service.answer = false
        await sut.requestFullPermissionIfNeeded()
        await sut.requestFullPermissionIfNeeded()

        XCTAssertEqual(service.requestCount, 2)
        let afterRefusal = await sut.permission()
        XCTAssertEqual(afterRefusal, .denied)
    }

    func testQuietRequest_asksNothing() async {
        let service = FakeNotificationPermissionService()

        await AndroidNotificationAuthorization(service: service).requestQuietPermissionIfNeeded()

        XCTAssertEqual(service.requestCount, 0)
    }
}

// MARK: - Private Methods

private extension AndroidNotificationAuthorizationTests {
    func assertPermission(
        _ expected: NotificationPermission,
        isGranted: Bool,
        isTurnedOff: Bool,
        wasAsked: Bool,
        line: UInt = #line
    ) async {
        let service = FakeNotificationPermissionService()
        service.isGranted = isGranted
        service.isTurnedOff = isTurnedOff
        service.wasAsked = wasAsked
        let permission = await AndroidNotificationAuthorization(service: service).permission()
        XCTAssertEqual(permission, expected, line: line)
    }
}
