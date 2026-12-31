import CoreDomain
import Foundation
import XCTest

@testable import Export

/// Day matching against time zones other than the device's. Stored dates can be read as a UTC day
/// (files exported from Keep) or a local day (hand-made files).
final class ImportAnalyzerTests: XCTestCase {
    func testLocalDayWestOfUTC_matchesHandMadeRow() throws {
        let analysis = try analyze(rowDate: "2024-01-15", existing: "2024-01-16T03:00:00Z", hoursFromUTC: -8)

        XCTAssertEqual(analysis.duplicates.count, 1)
    }

    func testUTCDayWestOfUTC_matchesExportedRow() throws {
        let analysis = try analyze(rowDate: "2024-01-16", existing: "2024-01-16T03:00:00Z", hoursFromUTC: -8)

        XCTAssertEqual(analysis.duplicates.count, 1)
    }

    func testLocalDayEastOfUTC_matchesHandMadeRow() throws {
        let analysis = try analyze(rowDate: "2024-01-16", existing: "2024-01-15T12:00:00Z", hoursFromUTC: 13)

        XCTAssertEqual(analysis.duplicates.count, 1)
    }

    func testNeitherDay_isNotADuplicate() throws {
        let analysis = try analyze(rowDate: "2024-01-14", existing: "2024-01-16T03:00:00Z", hoursFromUTC: -8)

        XCTAssertTrue(analysis.duplicates.isEmpty)
    }

    func testDisplayedDatesKeepTheFilesDay() throws {
        let calendar = calendar(hoursFromUTC: -8)

        let analysis = try analyze(rowDate: "2024-01-15", existing: "2024-01-16T03:00:00Z", hoursFromUTC: -8)

        let shown = try XCTUnwrap(analysis.duplicates.first?.fileTransaction.date)
        XCTAssertEqual(calendar.component(.day, from: shown), 15)
        XCTAssertEqual(calendar.component(.day, from: try XCTUnwrap(analysis.firstDate)), 15)
    }
}

// MARK: - Private Methods
private extension ImportAnalyzerTests {
    func calendar(hoursFromUTC: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: hoursFromUTC * 3_600) ?? .gmt
        return calendar
    }

    func analyze(
        rowDate: String,
        existing: String,
        hoursFromUTC: Int
    ) throws -> ImportAnalysis {
        let account = Account(id: "checking-id", name: "Checking", type: .bankAccount, currencyCode: "USD", initialBalance: 0)
        let transaction = Transaction(
            id: "existing",
            type: .expense,
            fromAmount: 50,
            toAmount: 0,
            fromAccountId: account.id,
            toAccountId: "",
            date: try XCTUnwrap(ISO8601DateFormatter().date(from: existing))
        )
        let analyzer = ImportAnalyzer(
            accounts: [account],
            categories: [],
            existingTransactions: [transaction],
            defaultCurrencyCode: "USD",
            localCalendar: calendar(hoursFromUTC: hoursFromUTC)
        )
        return analyzer.analyze(try CSVParser().parse("\(CSVSchema.headerRow)\n\(rowDate),expense,50,USD,Checking,,,,,,,\n"))
    }
}
