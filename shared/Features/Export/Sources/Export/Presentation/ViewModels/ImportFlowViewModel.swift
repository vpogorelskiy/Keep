import Analytics
import Assets
import CoreUI
import CoreUtilities
import ExportApi
import SwiftUI

public protocol ImportFlowViewModelDeps {
    var importTransactionsUseCase: ImportTransactionsUseCase { get }
    var exportExampleCSVUseCase: ExportExampleCSVUseCase { get }
    var analytics: any AnalyticsService { get }
    var uiTestImportFileURL: URL? { get }
    func formattedDay(_ date: Date) -> String
}

/// The plain reason a file can't be used, and what to do about it.
struct ImportFileProblem: Equatable {
    // MARK: - Public Variables

    let title: String
    let detail: String

    // MARK: - Constructors

    init(error: Error) {
        title = Strings.Export.fileProblemTitle
        switch error as? ImportTransactionsError {
        case .emptyFile:
            detail = Strings.Export.fileProblemEmpty
        case .missingColumns(let columns):
            detail = Strings.Export.fileProblemMissingColumns(columns.joined(separator: ", "))
        case .fileUnreadable, .rollbackIncomplete, .none:
            detail = Strings.Export.fileProblemUnreadable
        }
    }
}

/// The apply-to-all choice for duplicates.
enum ImportDuplicateChoice: Hashable {
    case skip
    case importAnyway
}

/// State of the whole CSV import flow, shared by its screens.
@MainActor
@Observable
final class ImportFlowViewModel {
    typealias Deps = ImportFlowViewModelDeps

    enum Phase: Equatable {
        case review
        case importing
        case result
    }

    // MARK: - Public Variables

    var isPickingFile = false
    private(set) var isLoadingPreview = false
    private(set) var fileProblem: ImportFileProblem?
    var showsReview = false
    var showsDuplicates = false
    var showsIssues = false
    private(set) var phase: Phase = .review
    private(set) var preview: ImportPreview?
    var options = ImportOptions()
    private(set) var progress = (current: 0, total: 0)
    private(set) var isCancelling = false
    private(set) var result: ImportResult?
    private(set) var isSavingTemplate = false
    var templateFileURL: URL?
    var issuesFileURL: URL?
    private(set) var isSavingIssues = false
    var toast: Toast?
    /// Becomes `true` when Done is tapped; the root screen then returns to Settings.
    private(set) var shouldClose = false

    var importableRowCount: Int {
        preview?.importableRowCount(options: options) ?? 0
    }

    var issues: [ImportRowIssue] {
        result?.issues ?? preview?.issues ?? []
    }

    /// `nil` when some duplicates are skipped and others imported.
    var duplicateChoice: ImportDuplicateChoice? {
        guard let preview, !preview.duplicateUnitIds.isEmpty else { return .skip }
        if options.importedDuplicateUnitIds.isEmpty { return .skip }
        return options.importedDuplicateUnitIds == preview.duplicateUnitIds ? .importAnyway : nil
    }

    var fileDetails: String {
        guard let preview else { return "" }
        let rows = Strings.Export.rowCount(preview.rowCount)
        guard let first = preview.firstDate, let last = preview.lastDate else { return rows }
        return Strings.Export.fileDetails(
            rows: rows,
            dates: Strings.Export.dateRange(from: deps.formattedDay(first), to: deps.formattedDay(last))
        )
    }

    /// Rows imported and skipped when the choices are mixed. A split counts fully.
    var mixedDuplicatesCounts: (imported: Int, skipped: Int) {
        guard let preview else { return (0, 0) }
        let duplicates = preview.units.filter(\.isDuplicate)
        let imported = duplicates
            .filter { options.importedDuplicateUnitIds.contains($0.id) }
            .reduce(0) { $0 + $1.rowCount }
        return (imported, duplicates.reduce(0) { $0 + $1.rowCount } - imported)
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    func formattedDay(_ date: Date) -> String {
        deps.formattedDay(date)
    }

    func chooseFile() {
        if let url = deps.uiTestImportFileURL {
            Task { await loadPreview(url: url) }
        } else {
            isPickingFile = true
        }
    }

    func handlePickerResult(_ result: Result<URL, Error>) async {
        switch result {
        case .success(let url):
            await loadPreview(url: url)
        case .failure(let error):
            Logger.shared.error("CSV file picker failed: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .open)
            fileProblem = ImportFileProblem(error: ImportTransactionsError.fileUnreadable)
        }
    }

    /// Reads the file and moves to Review. Writes nothing.
    func loadPreview(url: URL) async {
        isLoadingPreview = true
        defer { isLoadingPreview = false }
        do {
            preview = try await deps.importTransactionsUseCase.preview(fileURL: url)
            fileProblem = nil
            options = ImportOptions()
            result = nil
            phase = .review
            showsReview = true
        } catch {
            Logger.shared.error("CSV preview failed: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .read)
            fileProblem = ImportFileProblem(error: error)
        }
    }

    func setDuplicateChoice(_ choice: ImportDuplicateChoice?) {
        guard let choice, let preview else { return }
        options.importedDuplicateUnitIds = choice == .importAnyway ? preview.duplicateUnitIds : []
    }

    func isImported(_ pair: ImportDuplicatePair) -> Bool {
        options.importedDuplicateUnitIds.contains(pair.unitId)
    }

    func setImported(_ imported: Bool, for pair: ImportDuplicatePair) {
        if imported {
            options.importedDuplicateUnitIds.insert(pair.unitId)
        } else {
            options.importedDuplicateUnitIds.remove(pair.unitId)
        }
    }

    func startImport() {
        guard let preview, phase == .review else { return }
        let token = ImportCancellationToken()
        cancellation = token
        isCancelling = false
        phase = .importing
        progress = (0, importableRowCount)
        lastAnnouncedStep = 0

        let stream = deps.importTransactionsUseCase.execute(preview: preview, options: options, cancellation: token)
        importTask = Task { [weak self] in
            do {
                for try await event in stream {
                    self?.handle(event)
                }
            } catch {
                self?.handleImportFailure(error)
            }
        }
    }

    /// Asks the import to stop. It removes what it wrote, then reports `.cancelled`.
    func cancelImport() {
        guard phase == .importing, !isCancelling else { return }
        isCancelling = true
        cancellation?.cancel()
    }

    /// Waits for the running import. Lets tests observe the settled state.
    func waitForImport() async {
        await importTask?.value
    }

    /// Pops Review. The root screen sees `shouldClose` once it's on top again and leaves too.
    func finish() {
        shouldClose = true
        showsReview = false
    }

    func saveTemplate() async {
        guard !isSavingTemplate else { return }
        isSavingTemplate = true
        defer { isSavingTemplate = false }
        do {
            templateFileURL = try await deps.exportExampleCSVUseCase.execute()
        } catch {
            Logger.shared.error("CSV template failed: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .create)
            toast = Toast(message: Strings.Export.templateFailed)
        }
    }

    /// The template couldn't be written where the user wanted it (Android).
    func templateSavingFailed(_ error: Error) {
        Logger.shared.error("Saving the CSV template failed: \(error)")
        deps.analytics.trackError(layer: .presentation, error: error, operation: .save)
        toast = Toast(message: Strings.Export.templateFailed)
    }

    func clearTemplateFile() {
        remove(templateFileURL)
        templateFileURL = nil
    }

    func saveIssuesFile() async {
        guard let preview, !isSavingIssues else { return }
        isSavingIssues = true
        defer { isSavingIssues = false }
        do {
            issuesFileURL = try await deps.importTransactionsUseCase.writeIssuesFile(preview: preview, issues: issues)
        } catch {
            Logger.shared.error("CSV issues file failed: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .create)
            toast = Toast(message: Strings.Export.issuesFileFailed)
        }
    }

    /// The file of rows to fix couldn't be written where the user wanted it (Android).
    func issuesFileSavingFailed(_ error: Error) {
        Logger.shared.error("Saving the CSV issues file failed: \(error)")
        deps.analytics.trackError(layer: .presentation, error: error, operation: .save)
        toast = Toast(message: Strings.Export.issuesFileFailed)
    }

    func clearIssuesFile() {
        remove(issuesFileURL)
        issuesFileURL = nil
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var cancellation: ImportCancellationToken?
    private var importTask: Task<Void, Never>?
    private var lastAnnouncedStep = 0

    // MARK: - Constants

    private enum Constants {
        /// VoiceOver hears progress every quarter, not on each row.
        static let announcementSteps = 4
    }
}

// MARK: - Private Methods
private extension ImportFlowViewModel {
    func handle(_ event: ImportProgressEvent) {
        switch event {
        case let .progress(current, total):
            progress = (current, total)
            announceProgressIfNeeded()
        case .completed(let result):
            self.result = result
            phase = .result
        case .cancelled:
            isCancelling = false
            phase = .review
        }
    }

    func handleImportFailure(_ error: Error) {
        Logger.shared.error("CSV import failed: \(error.localizedDescription)")
        deps.analytics.trackError(layer: .presentation, error: error, operation: .write)
        isCancelling = false
        phase = .review
        let isIncomplete = (error as? ImportTransactionsError) == .rollbackIncomplete
        toast = Toast(message: isIncomplete ? Strings.Export.rollbackIncomplete : Strings.Export.importFailedMessage)
    }

    func announceProgressIfNeeded() {
        guard progress.total > 0 else { return }
        let step = progress.current * Constants.announcementSteps / progress.total
        guard step > lastAnnouncedStep else { return }
        lastAnnouncedStep = step
        let announcement = Strings.Export.progressCount(current: progress.current, total: progress.total)
        AccessibilityAnnouncement.post(announcement)
    }

    func remove(_ url: URL?) {
        if let url {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
