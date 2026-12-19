import CoreUI
import XCTest

/// States match the Penpot row "Export Transactions". "Exported" needs a completed system share,
/// which a test can't perform.
final class ExportTransactionsScreenshotTests: BaseScreenshotTest {
    func test_default() {
        open(fixture: "demo")
        _ = waitFor(UITestIdentifiers.Export.exportButton, timeout: 15)
        capture("Export Transactions")
    }

    func test_customPeriod() {
        open(fixture: "demo")
        waitFor(UITestIdentifiers.Export.period).buttons["Custom"].tap()
        _ = waitFor(UITestIdentifiers.Export.fromDate)
        capture("Custom Period")
    }

    func test_noTransactions() {
        open(fixture: nil)
        _ = waitFor(UITestIdentifiers.Export.emptyMessage, timeout: 15)
        capture("No Transactions")
    }
}

// MARK: - Private Methods
private extension ExportTransactionsScreenshotTests {
    func open(fixture: String?) {
        launch(fixture: fixture)
        openSettingsDestination(UITestIdentifiers.Settings.exportCSVRow)
    }
}
