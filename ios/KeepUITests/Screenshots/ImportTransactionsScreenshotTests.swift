import CoreUI
import XCTest

/// States match the Penpot row "Import Transactions". "Importing" is too brief to capture on a
/// small file.
final class ImportTransactionsScreenshotTests: BaseScreenshotTest {
    func test_start() {
        launchWithFile(csv: ImportTestCSV.full)
        openSettingsDestination(UITestIdentifiers.Settings.importCSVRow)
        _ = waitFor(UITestIdentifiers.Import.chooseFileButton)
        capture("Import Transactions")
    }

    func test_fileProblem() {
        launchWithFile(csv: ImportTestCSV.missingColumn)
        chooseImportFile()
        _ = waitFor(UITestIdentifiers.Import.problemCard, timeout: 15)
        capture("File Problem")
    }

    func test_review() {
        openReview()
        capture("Import Review")
    }

    func test_newItemsOff() {
        openReview()
        waitFor(UITestIdentifiers.Import.newAccountsToggle).switches.firstMatch.tap()
        waitFor(UITestIdentifiers.Import.newCategoriesToggle).switches.firstMatch.tap()
        capture("New Items Off")
    }

    func test_duplicates() {
        openReview()
        tapElement(UITestIdentifiers.Import.reviewDuplicatesRow)
        _ = waitFor(UITestIdentifiers.Import.duplicatesScreen)
        capture("Import Duplicates")
    }

    func test_duplicatesMixed() {
        openReview()
        tapElement(UITestIdentifiers.Import.reviewDuplicatesRow)
        waitFor(UITestIdentifiers.Import.pairChoice(row: 2)).buttons["Import"].tap()
        popNavigation()
        _ = waitFor(UITestIdentifiers.Import.reviewScreen)
        capture("Duplicates Mixed")
    }

    func test_issues() {
        openReview()
        revealElement(UITestIdentifiers.Import.problemsRow, in: UITestIdentifiers.Import.reviewScreen)
        tapElement(UITestIdentifiers.Import.problemsRow)
        _ = waitFor(UITestIdentifiers.Import.issuesScreen)
        capture("Import Issues")
    }

    func test_result() {
        launchWithFile(csv: ImportTestCSV.clean)
        chooseImportFile()
        waitForButton(UITestIdentifiers.Import.importButton, timeout: 15).tap()
        _ = waitFor(UITestIdentifiers.Import.resultTitle, timeout: 20)
        capture("Import Result")
    }

    func test_resultWithIssues() {
        openReview()
        waitForButton(UITestIdentifiers.Import.importButton).tap()
        _ = waitFor(UITestIdentifiers.Import.resultIssuesRow, timeout: 20)
        capture("With Issues")
    }
}

// MARK: - Private Methods
private extension ImportTransactionsScreenshotTests {
    func openReview() {
        launchWithFile(csv: ImportTestCSV.full)
        chooseImportFile()
        _ = waitFor(UITestIdentifiers.Import.importButton, timeout: 15)
    }

    func launchWithFile(csv: String) {
        app.launchEnvironment[AppLaunchArguments.importCSVEnvironmentKey] = csv
        launch(fixture: "demo")
    }
}
