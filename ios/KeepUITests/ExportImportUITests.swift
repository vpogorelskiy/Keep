import CoreUI
import XCTest

/// CSV export and import. The file picker is replaced by a launch-supplied CSV.
final class ExportImportUITests: BaseUITest {
    // MARK: - Export

    func testExportOpensFromSettings() {
        relaunchForDataSharing()
        openSettingsDestination(UITestIdentifiers.Settings.exportCSVRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Export.screen).exists)
        assertNavigationBarTitle("Export transactions")
    }

    func testExportHappyPathOpensShareSheet() {
        relaunchForDataSharing()
        openSettingsDestination(UITestIdentifiers.Settings.exportCSVRow)
        let button = waitForButton(UITestIdentifiers.Export.exportButton, timeout: 10)
        XCTAssertTrue(waitUntil(timeout: 10) { button.isEnabled })
        XCTAssertTrue(button.label.hasPrefix("Export "))
        button.tap()
        XCTAssertTrue(waitUntil(timeout: 10) { !button.isHittable }, "The share sheet should cover the screen")
    }

    func testExportWithNoTransactionsExplainsAndDisablesButton() {
        relaunchForDataSharing(fixture: nil)
        openSettingsDestination(UITestIdentifiers.Settings.exportCSVRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Export.emptyMessage, timeout: 10).exists)
        XCTAssertFalse(waitForButton(UITestIdentifiers.Export.exportButton).isEnabled)
    }

    // MARK: - Import

    func testImportHappyPathReturnsToSettings() {
        relaunchForDataSharing(csv: ImportTestCSV.clean)
        chooseImportFile()

        let importButton = waitForButton(UITestIdentifiers.Import.importButton, timeout: 10)
        XCTAssertEqual(importButton.label, "Import 2 transactions")
        importButton.tap()

        let title = waitFor(UITestIdentifiers.Import.resultTitle, timeout: 20)
        XCTAssertEqual(title.label, "2 transactions added")
        tapElement(UITestIdentifiers.Import.doneButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.list, timeout: 10).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Import.startScreen))
    }

    func testImportingTheSameFileTwiceSkipsEverything() {
        relaunchForDataSharing(csv: ImportTestCSV.clean)
        chooseImportFile()
        waitForButton(UITestIdentifiers.Import.importButton, timeout: 10).tap()
        tapElement(UITestIdentifiers.Import.doneButton)

        tapElement(UITestIdentifiers.Settings.importCSVRow)
        tapElement(UITestIdentifiers.Import.chooseFileButton)

        XCTAssertFalse(waitForButton(UITestIdentifiers.Import.importButton, timeout: 10).isEnabled)
    }

    func testBadFileShowsInlineProblem() {
        relaunchForDataSharing(csv: ImportTestCSV.missingColumn)
        chooseImportFile()

        XCTAssertTrue(waitFor(UITestIdentifiers.Import.problemCard, timeout: 10).label.contains("type"))
        XCTAssertEqual(waitForButton(UITestIdentifiers.Import.chooseFileButton).label, "Choose another file")
    }

    func testReviewReachesDuplicatesAndIssues() {
        relaunchForDataSharing(csv: ImportTestCSV.full)
        chooseImportFile()

        tapElement(UITestIdentifiers.Import.reviewDuplicatesRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Import.duplicatesScreen).exists)
        assertNavigationBarTitle("Review duplicates")
        popNavigation()

        revealElement(UITestIdentifiers.Import.problemsRow, in: UITestIdentifiers.Import.reviewScreen)
        tapElement(UITestIdentifiers.Import.problemsRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Import.issuesScreen).exists)
        XCTAssertTrue(waitForButton(UITestIdentifiers.Import.saveIssuesButton).isEnabled)
    }

    func testPerPairChoiceUpdatesImportCount() {
        relaunchForDataSharing(csv: ImportTestCSV.clean)
        chooseImportFile()
        XCTAssertEqual(waitForButton(UITestIdentifiers.Import.importButton, timeout: 10).label, "Import 2 transactions")

        tapElement(UITestIdentifiers.Import.reviewDuplicatesRow)
        waitFor(UITestIdentifiers.Import.pairChoice(row: 2)).buttons["Import"].tap()
        popNavigation()

        XCTAssertEqual(waitForButton(UITestIdentifiers.Import.importButton).label, "Import 3 transactions")
    }

    func testResultReachesIssues() {
        relaunchForDataSharing(csv: ImportTestCSV.full)
        chooseImportFile()
        waitForButton(UITestIdentifiers.Import.importButton, timeout: 10).tap()

        tapElement(UITestIdentifiers.Import.resultIssuesRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Import.issuesScreen).exists)
    }
}
