import CoreDomain
import Foundation
import RecurringApi
import ReminderAlarms
import XCTest

@MainActor
final class AndroidReminderCenterTests: XCTestCase {
    private let service = FakeReminderAlarmService()
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("reminders-\(UUID().uuidString)")
    private var now = Date()
    private lazy var sut = makeSut()

    override func setUp() async throws {
        try await super.setUp()
        now = try berlin("2026-11-16T08:00:00+01:00")
    }

    override func tearDown() async throws {
        if FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
        try await super.tearDown()
    }

    // MARK: - The alarm

    func testAdd_setsTheAlarmForTheEarliest() async throws {
        try await sut.add(try request("rent", day: 18))
        try await sut.add(try request("gym", day: 16))
        try await sut.add(try request("phone", day: 17))

        XCTAssertEqual(service.alarm, try berlin("2026-11-16T09:00:00+01:00"))
        XCTAssertEqual(service.alarmCount, 2, "the third one doesn't change the earliest")
        let pending = await sut.pendingRequestIdentifiers()
        XCTAssertEqual(Set(pending), [
            "recurring-reminder.rent.2026-11-18",
            "recurring-reminder.gym.2026-11-16",
            "recurring-reminder.phone.2026-11-17"
        ])
        XCTAssertTrue(service.posted.isEmpty)
    }

    func testAlarm_postsWhatIsDue_andSetsTheNextAlarm() async throws {
        try await sut.add(try request("rent", day: 16, body: "Rent is due today"))
        try await sut.add(try request("gym", day: 16))
        try await sut.add(try request("rent", day: 17))
        now = try berlin("2026-11-16T09:07:00+01:00")

        sut.refresh()

        XCTAssertEqual(Set(service.posted.map(\.ruleId)), ["rent", "gym"])
        let rent = try XCTUnwrap(service.posted.first { $0.ruleId == "rent" })
        XCTAssertEqual(rent.body, "Rent is due today")
        XCTAssertEqual(rent.occurrenceDay, CalendarDay(year: 2026, month: 11, day: 16))
        XCTAssertEqual(service.alarm, try berlin("2026-11-17T09:00:00+01:00"))
        // The second of the two alarms for the same moment.
        sut.refresh()
        XCTAssertEqual(service.posted.count, 2)
        // The next alarm can start a new process.
        makeSut().refresh()
        XCTAssertEqual(service.posted.count, 2)
    }

    func testRefresh_setsAnUnchangedAlarmAgain() async throws {
        try await sut.add(try request("rent", day: 16))
        service.forgetAlarm()

        sut.refresh()

        XCTAssertEqual(service.alarm, try berlin("2026-11-16T09:00:00+01:00"))
    }

    func testRestart_setsTheAlarmAgain_andPostsWhatWasMissed() async throws {
        try await sut.add(try request("rent", day: 16))
        try await sut.add(try request("rent", day: 17))
        service.forgetAlarm()
        now = try berlin("2026-11-16T21:00:00+01:00")

        sut = makeSut()
        sut.refresh()

        XCTAssertEqual(service.posted.map(\.identifier), ["recurring-reminder.rent.2026-11-16"])
        XCTAssertEqual(service.alarm, try berlin("2026-11-17T09:00:00+01:00"))
    }

    func testReminderOfAnEarlierDay_isDropped_exceptJustAfterMidnight() async throws {
        try await sut.add(try request("late", day: 16, hour: 23, minute: 55))
        now = try berlin("2026-11-17T00:20:00+01:00")
        sut.refresh()
        XCTAssertEqual(service.posted.map(\.ruleId), ["late"])

        try await sut.add(try request("rent", day: 17))
        now = try berlin("2026-11-18T08:00:00+01:00")
        sut.refresh()

        XCTAssertEqual(service.posted.map(\.ruleId), ["late"], "it isn't due today any more")
        let pending = await sut.pendingRequestIdentifiers()
        XCTAssertTrue(pending.isEmpty)
        XCTAssertNil(service.alarm)
    }

    func testTimeZoneChange_keepsTheWallClockTime() async throws {
        try await sut.add(try request("rent", day: 17))
        service.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))

        sut.refresh()

        XCTAssertEqual(service.alarm, try berlin("2026-11-17T09:00:00-05:00"))
    }

    func testTimeSkippedByDaylightSaving_isTheNextOneThatExists() async throws {
        now = try berlin("2027-03-27T08:00:00+01:00")

        try await sut.add(try request("rent", year: 2027, month: 3, day: 28, hour: 2, minute: 30))

        XCTAssertEqual(service.alarm, try berlin("2027-03-28T03:00:00+02:00"))
    }

    // MARK: - Changes

    func testRemove_leavesNoAlarmBehind_alsoAfterARestart() async throws {
        try await sut.add(try request("rent", day: 16))
        try await sut.add(try request("gym", day: 17))

        sut.removePendingRequests(identifiers: ["recurring-reminder.rent.2026-11-16"])
        XCTAssertEqual(service.alarm, try berlin("2026-11-17T09:00:00+01:00"))
        sut.removePendingRequests(identifiers: ["recurring-reminder.gym.2026-11-17"])
        XCTAssertNil(service.alarm)

        now = try berlin("2026-11-17T10:00:00+01:00")
        makeSut().refresh()
        XCTAssertTrue(service.posted.isEmpty)
    }

    func testAddAgain_replacesTextAndTime() async throws {
        try await sut.add(try request("rent", day: 16, body: "Rent is due today"))
        try await sut.add(try request("rent", day: 16, hour: 11, body: "Flat is due today"))
        XCTAssertEqual(service.alarm, try berlin("2026-11-16T11:00:00+01:00"))
        now = try berlin("2026-11-16T11:00:00+01:00")

        sut.refresh()

        XCTAssertEqual(service.posted.map(\.body), ["Flat is due today"])
    }

    /// The scheduler asks for the pending reminders before it replaces them, and drops those whose time has passed.
    func testPendingIdentifiers_postALateReminderFirst() async throws {
        try await sut.add(try request("rent", day: 16))
        now = try berlin("2026-11-16T09:03:00+01:00")

        let pending = await sut.pendingRequestIdentifiers()

        XCTAssertTrue(pending.isEmpty)
        XCTAssertEqual(service.posted.map(\.ruleId), ["rent"])
    }

    // MARK: - Failures

    func testNotificationsOffOrRefused_dropsTheReminder_andGoesOn() async throws {
        try await sut.add(try request("rent", day: 16))
        try await sut.add(try request("rent", day: 17))
        now = try berlin("2026-11-16T09:00:00+01:00")
        service.postError = ReminderAlarmError.notificationsOff

        sut.refresh()

        XCTAssertEqual(service.alarm, try berlin("2026-11-17T09:00:00+01:00"))
        now = try berlin("2026-11-17T09:00:00+01:00")
        service.postError = ReminderAlarmError.refused
        sut.refresh()
        XCTAssertNil(service.alarm)
        XCTAssertTrue(service.posted.isEmpty)
    }

    func testAlarmRefused_throws_andIsTriedAgain() async throws {
        service.alarmError = ReminderAlarmError.refused
        let request = try request("rent", day: 16)
        await assertThrows(ReminderAlarmError.refused) { try await self.sut.add(request) }

        service.alarmError = nil
        sut.refresh()

        XCTAssertEqual(service.alarm, try berlin("2026-11-16T09:00:00+01:00"))
    }

    func testFileCantBeWritten_throws_andKeepsNothing() async throws {
        // A file where the folder should be.
        try Data().write(to: folder)
        let request = try request("rent", day: 16)

        do {
            try await sut.add(request)
            XCTFail("the reminder would be lost with the process")
        } catch {
            let pending = await sut.pendingRequestIdentifiers()
            XCTAssertTrue(pending.isEmpty)
            XCTAssertNil(service.alarm)
        }
    }

    func testRemovalCantBeWritten_postsNothingWhileTheProcessLives() async throws {
        try await sut.add(try request("rent", day: 16))
        // A file where the folder should be.
        try FileManager.default.removeItem(at: folder)
        try Data().write(to: folder)

        sut.removePendingRequests(identifiers: ["recurring-reminder.rent.2026-11-16"])

        XCTAssertNil(service.alarm)
        now = try berlin("2026-11-16T10:00:00+01:00")
        let pending = await sut.pendingRequestIdentifiers()
        XCTAssertTrue(pending.isEmpty)
        XCTAssertTrue(service.posted.isEmpty)
    }

    func testDamagedFile_startsWithNone_andIsReplaced() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: fileURL)

        let pending = await sut.pendingRequestIdentifiers()
        XCTAssertTrue(pending.isEmpty)

        try await sut.add(try request("rent", day: 16))
        let afterRestart = await makeSut().pendingRequestIdentifiers()
        XCTAssertEqual(afterRestart, ["recurring-reminder.rent.2026-11-16"])
    }

    func testRequestWithoutATime_isRefused() async throws {
        let day = try XCTUnwrap(CalendarDay(year: 2026, month: 11, day: 16))
        let request = RecurringReminderRequest(
            reference: RecurrenceReference(ruleId: "rent", occurrenceDay: day),
            body: "",
            dateComponents: DateComponents(year: 2026, month: 11, day: 16),
            fireDate: now
        )

        await assertThrows(ReminderAlarmError.invalidDate) { try await self.sut.add(request) }
    }
}

// MARK: - Private Methods

private extension AndroidReminderCenterTests {
    var fileURL: URL { folder.appendingPathComponent("reminders.json") }

    /// As in a new process: only the file is left.
    func makeSut() -> AndroidReminderCenter {
        AndroidReminderCenter(service: service, fileURL: fileURL) { [unowned self] in now }
    }

    func berlin(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    func request(
        _ ruleId: String,
        year: Int = 2026,
        month: Int = 11,
        day: Int,
        hour: Int = 9,
        minute: Int = 0,
        body: String = "Due today"
    ) throws -> RecurringReminderRequest {
        let occurrenceDay = try XCTUnwrap(CalendarDay(year: year, month: month, day: day))
        return RecurringReminderRequest(
            reference: RecurrenceReference(ruleId: ruleId, occurrenceDay: occurrenceDay),
            body: body,
            dateComponents: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute),
            fireDate: now
        )
    }

    func assertThrows(
        _ expected: ReminderAlarmError,
        line: UInt = #line,
        _ body: () async throws -> Void
    ) async {
        do {
            try await body()
            XCTFail("nothing was thrown", line: line)
        } catch {
            XCTAssertEqual(error as? ReminderAlarmError, expected, line: line)
        }
    }
}
