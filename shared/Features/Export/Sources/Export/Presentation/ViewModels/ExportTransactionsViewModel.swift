#if canImport(SkipFuse)
import SkipFuse
#endif
import Analytics
import Assets
import CoreUI
import CoreUtilities
import ExportApi
import Foundation
import Observation

public protocol ExportTransactionsViewModelDeps {
    var exportTransactionsUseCase: ExportTransactionsUseCase { get }
    var analytics: any AnalyticsService { get }
    func formattedDay(_ date: Date) -> String
}

/// Which transactions the export covers.
enum ExportPeriod: Hashable {
    case allTime
    case thisYear
    case custom
}

/// Period, live summary, CSV export and the share-sheet file for `ExportTransactionsScreen`.
@MainActor
@Observable
final class ExportTransactionsViewModel {
    typealias Deps = ExportTransactionsViewModelDeps

    // MARK: - Public Variables

    var period: ExportPeriod = .allTime {
        didSet { refreshSummary() }
    }
    var customFrom: Date {
        didSet { refreshSummary() }
    }
    var customTo: Date {
        didSet { refreshSummary() }
    }
    /// `nil` while loading or after a failure, so nothing can be exported against an old summary.
    private(set) var summary: ExportSummary?
    private(set) var summaryFailed = false
    private(set) var isExporting = false
    var exportedFileURL: URL?
    var exportError: String?
    var toast: Toast?

    /// The latest day a custom range can end on.
    let today: Date

    var canExport: Bool {
        (summary?.transactionCount ?? 0) > 0 && !isExporting
    }

    var isEmpty: Bool {
        summary?.transactionCount == 0
    }

    var datesText: String {
        guard let first = summary?.firstDate, let last = summary?.lastDate else {
            return Strings.Export.noValue
        }
        return Strings.Export.dateRange(from: deps.formattedDay(first), to: deps.formattedDay(last))
    }

    var buttonTitle: String {
        guard let count = summary?.transactionCount, count > 0 else {
            return Strings.Export.screenTitle
        }
        return Strings.Export.exportButton(count: count)
    }

    // MARK: - Constructors

    init(
        deps: Deps,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        self.deps = deps
        self.calendar = calendar
        today = now
        customFrom = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? now
        customTo = now
    }

    // MARK: - Public Methods

    func start() {
        refreshSummary()
    }

    /// Waits for the summary request in flight. Lets tests observe the settled state.
    func waitForSummary() async {
        await summaryTask?.value
    }

    func export() async {
        guard canExport else { return }
        isExporting = true
        defer { isExporting = false }

        do {
            let useCase = deps.exportTransactionsUseCase
            if let range {
                exportedFileURL = try await useCase.execute(from: range.from, to: range.to)
            } else {
                exportedFileURL = try await useCase.executeAll()
            }
        } catch {
            exportError = Strings.Export.exportFailedMessage
            Logger.shared.error("CSV export failed: \(error.localizedDescription)")
            deps.analytics.trackError(layer: .presentation, error: error, operation: .create)
        }
    }

    /// Removes the temporary file, and confirms only if the user actually shared it.
    func finishSharing(completed: Bool) {
        clearExportedFile()
        if completed, let count = summary?.transactionCount {
            toast = Toast(message: Strings.Export.exportedToast(count: count), icon: Icons.Export.toastDone)
        }
    }

    /// The exported file couldn't be written where the user wanted it (Android).
    func savingFailed(_ error: Error) {
        Logger.shared.error("Saving the exported CSV failed: \(error)")
        deps.analytics.trackError(layer: .presentation, error: error, operation: .save)
        clearExportedFile()
        exportError = Strings.Export.exportFailedMessage
    }

    func clearExportedFile() {
        if let url = exportedFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        exportedFileURL = nil
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let calendar: Calendar
    private var summaryTask: Task<Void, Never>?
}

// MARK: - Private Methods
private extension ExportTransactionsViewModel {
    /// The dates to filter by, or `nil` for everything.
    var range: (from: Date, to: Date)? {
        switch period {
        case .allTime:
            return nil
        case .thisYear:
            return (calendar.date(from: calendar.dateComponents([.year], from: today)) ?? today, today)
        case .custom:
            return (customFrom, customTo)
        }
    }

    func refreshSummary() {
        summaryTask?.cancel()
        summary = nil
        summaryFailed = false
        let range = range
        let useCase = deps.exportTransactionsUseCase
        summaryTask = Task { [weak self] in
            do {
                let summary: ExportSummary
                if let range {
                    summary = try await useCase.summary(from: range.from, to: range.to)
                } else {
                    summary = try await useCase.summaryAll()
                }
                guard !Task.isCancelled else { return }
                self?.summary = summary
            } catch {
                guard !Task.isCancelled else { return }
                Logger.shared.error("CSV export summary failed: \(error.localizedDescription)")
                self?.summaryFailed = true
            }
        }
    }
}
