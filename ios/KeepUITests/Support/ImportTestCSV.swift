import CoreUI
import Foundation
import XCTest

/// CSV files for the import flow, built against the "demo" fixture so some rows are duplicates.
enum ImportTestCSV {
    static let header = "date,type,from_amount,from_currency,from_account,to_amount,to_currency,to_account,category,note,description,groupId,tags"

    /// New items, three duplicates and two rows that can't be imported.
    static var full: String {
        (clean.components(separatedBy: "\n") + [
            "not-a-date,expense,5,USD,Cash,,,,,,,,",
            "\(day(0)),expense,abc,USD,Cash,,,,,,,,"
        ]).joined(separator: "\n")
    }

    /// The same file without the rows that can't be imported.
    static var clean: String {
        [
            header,
            "\(day(0)),expense,4.80,USD,Cash,,,,Food|Restaurants & cafes,Coffee,,,",
            "\(day(1)),expense,86.45,USD,Everyday Card,,,,Food|Takeaway & delivery,,Supermarket,,",
            "\(day(2)),expense,24.30,USD,Everyday Card,,,,,,Taxi home,,",
            "\(day(0)),expense,10,USD,Revolut,,,,Coffee shops,,Beans,,",
            "\(day(1)),expense,12,USD,Cash,,,,,,Bakery,,"
        ].joined(separator: "\n")
    }

    /// A header without the required `type` column, so the whole file is rejected.
    static let missingColumn = "date,from_amount\n2025-01-01,5\n"
}

// MARK: - Private Methods
private extension ImportTestCSV {
    /// A local calendar day, written the way the fixture's `daysAgo` resolves it.
    static func day(_ daysAgo: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date()) ?? Date()
        return formatter.string(from: date)
    }
}

extension BaseUITest {
    /// Relaunches with the demo data and, optionally, a CSV for the picker.
    func relaunchForDataSharing(
        fixture: String? = "demo",
        csv: String? = nil
    ) {
        app.terminate()
        var arguments = Self.defaultLaunchArguments
        if let fixture {
            arguments += [AppLaunchArguments.uiFixture, fixture]
        }
        app.launchArguments = arguments
        app.launchEnvironment[AppLaunchArguments.importCSVEnvironmentKey] = csv ?? ""
        app.launch()
    }

    /// Opens Import and picks the launch CSV.
    func chooseImportFile() {
        openSettingsDestination(UITestIdentifiers.Settings.importCSVRow)
        tapElement(UITestIdentifiers.Import.chooseFileButton)
    }
}
