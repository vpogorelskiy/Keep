import Analytics
import Assets
import ExportApi
import Foundation
import XCTest

@testable import Export

@MainActor
final class ExportTransactionsViewModelTests: XCTestCase {
    // MARK: - Private Variables

    private var useCase: MockExportUseCase!
    private var analytics: MockAnalyticsService!

    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        useCase = MockExportUseCase()
        analytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        useCase = nil
        analytics = nil
        try await super.tearDown()
    }

    // MARK: - Summary

    func testStart_loadsAllTimeSummary() async {
        useCase.allSummary = makeSummary(count: 1_248)
        let sut = makeSUT()

        sut.start()
        await sut.waitForSummary()

        XCTAssertEqual(sut.summary?.transactionCount, 1_248)
        XCTAssertTrue(sut.canExport)
        XCTAssertEqual(useCase.rangeRequests.count, 0)
    }

    func testPeriodThisYear_requestsFromFirstOfYear() async throws {
        useCase.rangeSummary = makeSummary(count: 3)
        let calendar = utcCalendar
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 9)))
        let sut = ExportTransactionsViewModel(deps: StubDeps(exportTransactionsUseCase: useCase, analytics: analytics), now: now, calendar: calendar)

        sut.period = .thisYear
        await sut.waitForSummary()

        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))
        XCTAssertEqual(useCase.rangeRequests.last?.from, start)
        XCTAssertEqual(useCase.rangeRequests.last?.to, now)
    }

    func testCustomRange_requestsChosenDates() async {
        useCase.rangeSummary = makeSummary(count: 1)
        let from = Date(timeIntervalSince1970: 1_000)
        let to = Date(timeIntervalSince1970: 2_000)
        let sut = makeSUT()

        sut.customFrom = from
        sut.customTo = to
        sut.period = .custom
        await sut.waitForSummary()

        XCTAssertEqual(useCase.rangeRequests.last?.from, from)
        XCTAssertEqual(useCase.rangeRequests.last?.to, to)
    }

    func testZeroTransactions_disablesExport() async {
        useCase.allSummary = makeSummary(count: 0)
        let sut = makeSUT()

        sut.start()
        await sut.waitForSummary()

        XCTAssertTrue(sut.isEmpty)
        XCTAssertFalse(sut.canExport)
        XCTAssertEqual(sut.buttonTitle, Strings.Export.screenTitle)
    }

    func testSummaryFailure_blocksExportAndCanBeRetried() async {
        useCase.allSummary = makeSummary(count: 5)
        let sut = makeSUT()
        sut.start()
        await sut.waitForSummary()

        useCase.summaryError = TestError.generic
        sut.period = .allTime
        await sut.waitForSummary()
        XCTAssertTrue(sut.summaryFailed)
        XCTAssertNil(sut.summary)
        XCTAssertFalse(sut.canExport)

        useCase.summaryError = nil
        sut.start()
        await sut.waitForSummary()
        XCTAssertFalse(sut.summaryFailed)
        XCTAssertEqual(sut.summary?.transactionCount, 5)
    }

    func testChangingPeriod_blocksExportUntilTheNewSummaryArrives() async {
        useCase.allSummary = makeSummary(count: 5)
        useCase.rangeSummary = makeSummary(count: 1)
        let sut = makeSUT()
        sut.start()
        await sut.waitForSummary()

        sut.period = .thisYear

        XCTAssertNil(sut.summary)
        XCTAssertFalse(sut.canExport)
        await sut.waitForSummary()
        XCTAssertEqual(sut.summary?.transactionCount, 1)
    }

    // MARK: - Exporting the chosen period

    func testExport_allTimeExportsEverything() async throws {
        useCase.allSummary = makeSummary(count: 2)
        useCase.fileURL = URL(fileURLWithPath: "/tmp/all.csv")
        let sut = makeSUT()
        sut.start()
        await sut.waitForSummary()

        await sut.export()

        XCTAssertEqual(useCase.executeAllCount, 1)
        XCTAssertTrue(useCase.exportRanges.isEmpty)
    }

    func testExport_thisYearExportsFromFirstOfYear() async throws {
        let calendar = utcCalendar
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 9)))
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))
        useCase.rangeSummary = makeSummary(count: 2)
        useCase.fileURL = URL(fileURLWithPath: "/tmp/year.csv")
        let sut = ExportTransactionsViewModel(deps: StubDeps(exportTransactionsUseCase: useCase, analytics: analytics), now: now, calendar: calendar)
        sut.period = .thisYear
        await sut.waitForSummary()

        await sut.export()

        XCTAssertEqual(useCase.executeAllCount, 0)
        XCTAssertEqual(useCase.exportRanges.first?.from, start)
        XCTAssertEqual(useCase.exportRanges.first?.to, now)
    }

    func testExport_customExportsTheChosenDates() async {
        let from = Date(timeIntervalSince1970: 1_000)
        let to = Date(timeIntervalSince1970: 2_000)
        useCase.rangeSummary = makeSummary(count: 2)
        useCase.fileURL = URL(fileURLWithPath: "/tmp/custom.csv")
        let sut = makeSUT()
        sut.customFrom = from
        sut.customTo = to
        sut.period = .custom
        await sut.waitForSummary()

        await sut.export()

        XCTAssertEqual(useCase.executeAllCount, 0)
        XCTAssertEqual(useCase.exportRanges.first?.from, from)
        XCTAssertEqual(useCase.exportRanges.first?.to, to)
    }

    // MARK: - Sharing

    func testFinishSharing_completed_showsToastAndRemovesFile() async throws {
        let sut = try await makeExportedSUT()
        let url = try XCTUnwrap(sut.exportedFileURL)

        sut.finishSharing(completed: true)

        XCTAssertEqual(sut.toast?.message, Strings.Export.exportedToast(count: 2))
        XCTAssertNil(sut.exportedFileURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testFinishSharing_cancelled_noToastButRemovesFile() async throws {
        let sut = try await makeExportedSUT()
        let url = try XCTUnwrap(sut.exportedFileURL)

        sut.finishSharing(completed: false)

        XCTAssertNil(sut.toast)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testSavingFailed_showsTheErrorAndRemovesTheFile() async throws {
        let sut = try await makeExportedSUT()
        let url = try XCTUnwrap(sut.exportedFileURL)

        sut.savingFailed(TestError.generic)

        XCTAssertEqual(analytics.recordedErrors.count, 1)
        XCTAssertEqual(sut.exportError, Strings.Export.exportFailedMessage)
        XCTAssertNil(sut.toast)
        XCTAssertNil(sut.exportedFileURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testExportFailure_setsLocalizedError() async {
        useCase.allSummary = makeSummary(count: 2)
        useCase.exportError = TestError.generic
        let sut = makeSUT()
        sut.start()
        await sut.waitForSummary()

        await sut.export()

        XCTAssertEqual(sut.exportError, Strings.Export.exportFailedMessage)
        XCTAssertFalse(sut.isExporting)
    }
}

// MARK: - Private Methods
private extension ExportTransactionsViewModelTests {
    var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    func makeSUT() -> ExportTransactionsViewModel {
        ExportTransactionsViewModel(deps: StubDeps(exportTransactionsUseCase: useCase, analytics: analytics))
    }

    func makeExportedSUT() async throws -> ExportTransactionsViewModel {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".csv")
        try Data().write(to: url)
        useCase.allSummary = makeSummary(count: 2)
        useCase.fileURL = url
        let sut = makeSUT()
        sut.start()
        await sut.waitForSummary()
        await sut.export()
        return sut
    }

    func makeSummary(count: Int) -> ExportSummary {
        ExportSummary(transactionCount: count, firstDate: nil, lastDate: nil, fileName: "keep.csv")
    }
}

// MARK: - Mocks

private enum TestError: Error {
    case generic
}

private struct StubDeps: ExportTransactionsViewModelDeps {
    let exportTransactionsUseCase: ExportTransactionsUseCase
    let analytics: any AnalyticsService
    func formattedDay(_ date: Date) -> String { "day" }
}

private final class MockExportUseCase: ExportTransactionsUseCase, @unchecked Sendable {
    var allSummary: ExportSummary?
    var rangeSummary: ExportSummary?
    var rangeRequests: [(from: Date, to: Date)] = []
    var fileURL: URL?
    var exportError: Error?
    var summaryError: Error?
    var executeAllCount = 0
    var exportRanges: [(from: Date, to: Date)] = []

    /// Changing the custom dates refreshes the summary for the current period too.
    func summaryAll() async throws -> ExportSummary {
        if let summaryError { throw summaryError }
        return allSummary ?? ExportSummary(transactionCount: 0, firstDate: nil, lastDate: nil, fileName: "")
    }

    func summary(from startDate: Date, to endDate: Date) async throws -> ExportSummary {
        rangeRequests.append((startDate, endDate))
        return try XCTUnwrap(rangeSummary)
    }

    func executeAll() async throws -> URL {
        if let exportError { throw exportError }
        executeAllCount += 1
        return try XCTUnwrap(fileURL)
    }

    func execute(from startDate: Date, to endDate: Date) async throws -> URL {
        if let exportError { throw exportError }
        exportRanges.append((startDate, endDate))
        return try XCTUnwrap(fileURL)
    }
}
