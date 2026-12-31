import Analytics
import CoreDomain
import Assets
import ExportApi
import Foundation
import XCTest

@testable import Export

@MainActor
final class ImportFlowViewModelTests: XCTestCase {
    // MARK: - Private Variables

    private var useCase: MockImportUseCase!
    private var template: MockTemplateUseCase!
    private var analytics: MockAnalyticsService!

    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        useCase = MockImportUseCase()
        template = MockTemplateUseCase()
        analytics = MockAnalyticsService()
    }

    override func tearDown() async throws {
        useCase = nil
        template = nil
        analytics = nil
        try await super.tearDown()
    }

    // MARK: - Choosing a file

    func testLoadPreview_movesToReviewAndClearsProblem() async {
        useCase.preview = makePreview()
        let sut = makeSUT()

        await sut.loadPreview(url: fileURL)

        XCTAssertTrue(sut.showsReview)
        XCTAssertNil(sut.fileProblem)
        XCTAssertEqual(sut.preview, useCase.preview)
    }

    func testLoadPreview_badFile_showsInlineProblemAndStays() async {
        useCase.previewError = ImportTransactionsError.missingColumns(["type"])
        let sut = makeSUT()

        await sut.loadPreview(url: fileURL)

        XCTAssertFalse(sut.showsReview)
        XCTAssertNotNil(sut.fileProblem)
        XCTAssertEqual(analytics.recordedErrors.count, 1)
        XCTAssertTrue(sut.fileProblem?.detail.contains("type") == true)
    }

    func testLoadPreview_unexpectedError_stillHasLocalizedDetail() async {
        useCase.previewError = TestError.generic
        let sut = makeSUT()

        await sut.loadPreview(url: fileURL)

        XCTAssertEqual(sut.fileProblem?.detail, Strings.Export.fileProblemUnreadable)
    }

    func testPickedFile_isRead() async {
        useCase.preview = makePreview()
        let sut = makeSUT()

        await sut.handlePickerResult(.success(fileURL))

        XCTAssertTrue(sut.showsReview)
        XCTAssertNil(sut.fileProblem)
    }

    func testPickerFailure_showsProblem() async {
        let sut = makeSUT()

        await sut.handlePickerResult(.failure(TestError.generic))

        XCTAssertEqual(sut.fileProblem?.detail, Strings.Export.fileProblemUnreadable)
    }

    func testChooseFile_opensPickerOutsideUITests() {
        let sut = makeSUT()

        sut.chooseFile()

        XCTAssertTrue(sut.isPickingFile)
    }

    // MARK: - Duplicate choices

    func testDuplicateChoice_defaultsToSkip() async {
        let sut = await makeLoadedSUT()

        XCTAssertEqual(sut.duplicateChoice, .skip)
        XCTAssertEqual(sut.importableRowCount, 1)
    }

    func testDuplicateChoice_importAnywayImportsAll() async {
        let sut = await makeLoadedSUT()

        sut.setDuplicateChoice(.importAnyway)

        XCTAssertEqual(sut.duplicateChoice, .importAnyway)
        XCTAssertEqual(sut.importableRowCount, 3)
    }

    func testPerPairChoice_mixedSelectsNeitherAndCounts() async throws {
        let sut = await makeLoadedSUT()

        sut.setImported(true, for: try XCTUnwrap(sut.preview?.duplicates.first))

        XCTAssertNil(sut.duplicateChoice)
        XCTAssertEqual(sut.mixedDuplicatesCounts.imported, 1)
        XCTAssertEqual(sut.mixedDuplicatesCounts.skipped, 1)
        XCTAssertEqual(sut.importableRowCount, 2)
    }

    // MARK: - Importing

    func testImport_completed_showsResultWithIssues() async {
        let issue = ImportRowIssue(lineNumber: 4, reason: .invalidAmount)
        let result = ImportResult(imported: 1, skippedDuplicates: 2, skippedMissingItems: 0, issues: [issue])
        useCase.events = [.progress(current: 1, total: 1), .completed(result)]
        let sut = await makeLoadedSUT()

        sut.startImport()
        XCTAssertEqual(sut.phase, .importing)
        await sut.waitForImport()

        XCTAssertEqual(sut.phase, .result)
        XCTAssertEqual(sut.result, result)
        XCTAssertEqual(sut.issues, [issue])
    }

    func testImport_passesChoicesToUseCase() async {
        useCase.events = [.cancelled]
        let sut = await makeLoadedSUT()
        sut.options.createAccounts = false

        sut.startImport()
        await sut.waitForImport()

        XCTAssertEqual(useCase.lastOptions?.createAccounts, false)
    }

    func testCancel_signalsTokenAndReturnsToReview() async {
        useCase.waitsForCancellation = true
        let sut = await makeLoadedSUT()

        sut.startImport()
        sut.cancelImport()
        XCTAssertTrue(sut.isCancelling)
        await sut.waitForImport()

        XCTAssertFalse(sut.isCancelling)
        XCTAssertEqual(sut.phase, .review)
        XCTAssertNil(sut.result)
    }

    func testImportFailure_returnsToReviewWithToast() async {
        useCase.streamError = TestError.generic
        let sut = await makeLoadedSUT()

        sut.startImport()
        await sut.waitForImport()

        XCTAssertEqual(sut.phase, .review)
        XCTAssertEqual(sut.toast?.message, Strings.Export.importFailedMessage)
    }

    func testImportFailure_incompleteRollbackSaysSo() async {
        useCase.streamError = ImportTransactionsError.rollbackIncomplete
        let sut = await makeLoadedSUT()

        sut.startImport()
        await sut.waitForImport()

        XCTAssertEqual(sut.phase, .review)
        XCTAssertEqual(sut.toast?.message, Strings.Export.rollbackIncomplete)
    }

    func testFinish_popsReviewAndRequestsClose() async {
        let sut = await makeLoadedSUT()

        sut.finish()

        XCTAssertTrue(sut.shouldClose)
        XCTAssertFalse(sut.showsReview)
    }

    // MARK: - Template and issues file

    func testSaveTemplate_success_setsFile() async throws {
        let url = try makeTemporaryFile()
        template.url = url
        let sut = makeSUT()

        await sut.saveTemplate()

        XCTAssertEqual(sut.templateFileURL, url)
        sut.clearTemplateFile()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testSaveTemplate_failure_isShownToTheUser() async {
        template.error = TestError.generic
        let sut = makeSUT()

        await sut.saveTemplate()

        XCTAssertEqual(sut.toast?.message, Strings.Export.templateFailed)
    }

    func testTemplateSavingFailed_isShownToTheUser() {
        let sut = makeSUT()

        sut.templateSavingFailed(TestError.generic)

        XCTAssertEqual(analytics.recordedErrors.count, 1)
        XCTAssertEqual(sut.toast?.message, Strings.Export.templateFailed)
    }

    func testIssuesFileSavingFailed_isShownToTheUser() {
        let sut = makeSUT()

        sut.issuesFileSavingFailed(TestError.generic)

        XCTAssertEqual(analytics.recordedErrors.count, 1)
        XCTAssertEqual(sut.toast?.message, Strings.Export.issuesFileFailed)
    }

    func testSaveIssuesFile_setsFileAndCleansUp() async throws {
        let url = try makeTemporaryFile()
        useCase.issuesFileURL = url
        let sut = await makeLoadedSUT()

        await sut.saveIssuesFile()

        XCTAssertEqual(sut.issuesFileURL, url)
        sut.clearIssuesFile()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }
}

// MARK: - Private Methods
private extension ImportFlowViewModelTests {
    var fileURL: URL { URL(fileURLWithPath: "/tmp/file.csv") }

    func makeSUT() -> ImportFlowViewModel {
        ImportFlowViewModel(deps: StubDeps(importTransactionsUseCase: useCase, exportExampleCSVUseCase: template, analytics: analytics))
    }

    func makeLoadedSUT() async -> ImportFlowViewModel {
        useCase.preview = makePreview()
        let sut = makeSUT()
        await sut.loadPreview(url: fileURL)
        return sut
    }

    func makeTemporaryFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".csv")
        try Data().write(to: url)
        return url
    }

    func makePreview() -> ImportPreview {
        let side = ImportComparedTransaction(
            title: nil,
            amount: 1,
            currencyCode: "USD",
            type: .expense,
            date: Date(timeIntervalSince1970: 0),
            accountName: "A",
            categoryName: nil
        )
        func pair(_ line: Int, unit: String) -> ImportDuplicatePair {
            ImportDuplicatePair(lineNumber: line, unitId: unit, fileTransaction: side, existingTransaction: side)
        }
        func unit(_ id: String, duplicate: Bool) -> ImportUnitSummary {
            ImportUnitSummary(id: id, rowCount: 1, needsNewAccount: false, needsNewCategory: false, isDuplicate: duplicate)
        }
        return ImportPreview(
            fileName: "file.csv",
            contents: "",
            rowCount: 3,
            firstDate: nil,
            lastDate: nil,
            newAccounts: [],
            newCategories: [],
            units: [unit("a", duplicate: false), unit("b", duplicate: true), unit("c", duplicate: true)],
            duplicates: [pair(3, unit: "b"), pair(4, unit: "c")],
            issues: []
        )
    }
}

// MARK: - Mocks

private enum TestError: Error {
    case generic
}

private struct StubDeps: ImportFlowViewModelDeps {
    let importTransactionsUseCase: ImportTransactionsUseCase
    let exportExampleCSVUseCase: ExportExampleCSVUseCase
    let analytics: any AnalyticsService
    var uiTestImportFileURL: URL? { nil }
    func formattedDay(_ date: Date) -> String { "day" }
}

private final class MockTemplateUseCase: ExportExampleCSVUseCase, @unchecked Sendable {
    var url: URL?
    var error: Error?

    func execute() async throws -> URL {
        if let error { throw error }
        return try XCTUnwrap(url)
    }
}

private final class MockImportUseCase: ImportTransactionsUseCase, @unchecked Sendable {
    var preview: ImportPreview?
    var previewError: Error?
    var events: [ImportProgressEvent] = []
    var streamError: Error?
    var waitsForCancellation = false
    var issuesFileURL: URL?
    var lastOptions: ImportOptions?

    func preview(fileURL: URL) async throws -> ImportPreview {
        if let previewError { throw previewError }
        return try XCTUnwrap(preview)
    }

    func execute(
        preview: ImportPreview,
        options: ImportOptions,
        cancellation: ImportCancellationToken
    ) -> AsyncThrowingStream<ImportProgressEvent, Error> {
        lastOptions = options
        let events = events
        let streamError = streamError
        let waitsForCancellation = waitsForCancellation
        return AsyncThrowingStream { continuation in
            Task {
                while waitsForCancellation && !cancellation.isCancelled {
                    await Task.yield()
                }
                if waitsForCancellation { continuation.yield(.cancelled) }
                if let streamError {
                    continuation.finish(throwing: streamError)
                    return
                }
                events.forEach { continuation.yield($0) }
                continuation.finish()
            }
        }
    }

    func writeIssuesFile(preview: ImportPreview, issues: [ImportRowIssue]) async throws -> URL {
        try XCTUnwrap(issuesFileURL)
    }
}
