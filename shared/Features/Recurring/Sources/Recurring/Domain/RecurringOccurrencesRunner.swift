import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import StorageApi
import TransactionsApi

public protocol RecurringOccurrencesRunnerDeps {
    var recurringRuleRepository: RecurringRuleRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var draftRepository: DraftRepository { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var createTransactionUseCase: CreateTransactionUseCase { get }
    var clock: RecurringClock { get }
    var analytics: any AnalyticsService { get }
    /// The member's sharing name (`sharingUserName`): the `createdBy` of drafts they confirm.
    var currentUserName: String? { get }
    /// Whether the synced document is open and writable. Without it shared rules aren't generated
    /// (their writes would be refused) and deletions can't be checked.
    var isDocumentAvailable: Bool { get }
    /// Whether the transaction with `id` was deleted in the document (tombstoned).
    func isTransactionDeleted(id: String) async throws -> Bool
    /// Ids of the accounts that exist: an automatic occurrence needs its account.
    func accountIds() async throws -> Set<String>
    /// Ids of the categories that exist: an automatic occurrence needs its category.
    func categoryIds() async throws -> Set<String>
}

/// The occurrence generator and the draft reconcile, run one at a time.
///
/// Every call waits for the calls before it, so two runs never look at the same state and create an
/// occurrence twice. One instance per app (a singleton in the container).
@MainActor
public final class RecurringOccurrencesRunner {
    public typealias Deps = RecurringOccurrencesRunnerDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
        reconciler = RecurringDraftReconciler(deps: deps)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let reconciler: RecurringDraftReconciler
    /// The last queued run; the next one waits for it.
    private var tail: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        /// Catch-up after days without the app: at most this many due days per rule.
        static let catchUpLimit = 12
        static let logTag = "[RecurringOccurrences]"
    }
}

// MARK: - GenerateRecurringOccurrencesUseCase

extension RecurringOccurrencesRunner: GenerateRecurringOccurrencesUseCase {
    @discardableResult
    public func execute() async -> RecurringOccurrencesReport {
        await serialized { runner in
            var report = RecurringOccurrencesReport()
            await runner.generate(into: &report)
            if !report.wasCancelled {
                await runner.reconciler.reconcile(into: &report)
            }
            return report
        }
    }
}

// MARK: - Private Methods

private extension RecurringOccurrencesRunner {
    /// Runs `work` after every call queued before it. Cancelling the caller cancels its own run.
    func serialized(
        _ work: @escaping @MainActor (RecurringOccurrencesRunner) async -> RecurringOccurrencesReport
    ) async -> RecurringOccurrencesReport {
        let previous = tail
        let run = Task { @MainActor [unowned self] in
            await previous?.value
            return await work(self)
        }
        tail = Task { _ = await run.value }
        return await withTaskCancellationHandler {
            await run.value
        } onCancel: {
            run.cancel()
        }
    }

    // MARK: - Generate

    func generate(into report: inout RecurringOccurrencesReport) async {
        let rules: [RecurringRule]
        var draftIds: Set<String>
        do {
            // Drafts before rules: a skip writes the rule's skipped day before deleting the draft, so a
            // draft skipped between the two reads is either still read here or already skipped in the
            // rules read next, never drafted again.
            draftIds = Set(try await deps.draftRepository.getDrafts().map(\.id))
            rules = try await deps.recurringRuleRepository.getRules()
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while reading rules or drafts; the next run goes on")
            report.wasCancelled = true
            return
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read rules or drafts; nothing generated: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .read)
            return
        }
        let today = deps.clock.today
        var context = GenerationContext(
            today: today,
            isDocumentAvailable: deps.isDocumentAvailable
        )
        for rule in rules {
            guard !Task.isCancelled else {
                Logger.shared.info("\(Constants.logTag) Cancelled; the next run goes on")
                report.wasCancelled = true
                return
            }
            guard let days = dueDays(of: rule, context: context, report: &report) else { continue }
            await generate(days, of: rule, draftIds: &draftIds, context: &context, report: &report)
            if report.wasCancelled { return }
        }
    }

    /// The days `rule` should have an occurrence on, before checking what exists; nil when the rule
    /// isn't generated now.
    func dueDays(
        of rule: RecurringRule,
        context: GenerationContext,
        report: inout RecurringOccurrencesReport
    ) -> [CalendarDay]? {
        guard rule.isSupported, let schedule = rule.schedule else {
            Logger.shared.info("\(Constants.logTag) Rule \(rule.id) isn't supported by this version (\(rule.type.storedValue), \(rule.frequency.storedValue), every \(rule.interval), unreadable days \(rule.unreadableDays)); skipped")
            return nil
        }
        guard !rule.isEnded(asOf: context.today) else { return nil }
        if rule.scope == .shared, !context.isDocumentAvailable {
            if !report.skippedSharedRules {
                Logger.shared.info("\(Constants.logTag) No document open: shared rules wait for the next run")
            }
            report.skippedSharedRules = true
            return nil
        }
        let days = schedule.latestOccurrences(
            onOrBefore: context.today,
            notBefore: max(rule.generateFrom, rule.startDate),
            limit: Constants.catchUpLimit
        )
        return days.filter { !rule.skippedDates.contains($0) }
    }

    func generate(
        _ days: [CalendarDay],
        of rule: RecurringRule,
        draftIds: inout Set<String>,
        context: inout GenerationContext,
        report: inout RecurringOccurrencesReport
    ) async {
        let candidates = days
            .map { (day: $0, id: rule.occurrenceId(on: $0)) }
            .filter { !draftIds.contains($0.id) }
        guard !candidates.isEmpty else { return }
        let existing: Set<String>
        do {
            existing = Set(try await deps.getTransactionsUseCase.execute(ids: candidates.map(\.id)).map(\.id))
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while looking up the occurrences of rule \(rule.id); the next run goes on")
            report.wasCancelled = true
            return
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't look up the occurrences of rule \(rule.id): \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .transaction, operation: .read)
            report.failedOccurrences += candidates.count
            return
        }
        for candidate in candidates where !existing.contains(candidate.id) {
            guard !Task.isCancelled else {
                Logger.shared.info("\(Constants.logTag) Cancelled; the next run goes on")
                report.wasCancelled = true
                return
            }
            if rule.scope == .shared, context.stopsSharedWrites {
                report.skippedSharedRules = true
                return
            }
            let isDeleted = await isDeleted(candidate.id, report: &report)
            if report.wasCancelled { return }
            guard !isDeleted else { continue }
            let created = await createOccurrence(of: rule, on: candidate.day, id: candidate.id, context: &context, report: &report)
            if report.wasCancelled { return }
            if created { draftIds.insert(candidate.id) }
        }
    }

    /// Whether the occurrence was deleted (confirmed, then deleted). Unknown → treated as deleted, so
    /// nothing is created that the user removed; the next run asks again. Cancelled → also true, with
    /// `report.wasCancelled` set.
    func isDeleted(
        _ id: String,
        report: inout RecurringOccurrencesReport
    ) async -> Bool {
        do {
            return try await deps.isTransactionDeleted(id: id)
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while checking whether \(id) was deleted; the next run goes on")
            report.wasCancelled = true
            return true
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't check whether \(id) was deleted; not creating it now: \(error)")
            deps.analytics.trackError(layer: .automerge, error: error, entityType: .transaction, operation: .read)
            report.failedOccurrences += 1
            return true
        }
    }

    /// Saves one occurrence. Returns true when a draft was saved (so the run doesn't save it twice).
    func createOccurrence(
        of rule: RecurringRule,
        on day: CalendarDay,
        id: String,
        context: inout GenerationContext,
        report: inout RecurringOccurrencesReport
    ) async -> Bool {
        if rule.addAutomatically {
            switch await createTransaction(of: rule, on: day, id: id, context: &context) {
            case .created:
                report.transactionsCreated.append(id)
                deps.analytics.track(.recurringOccurrenceCreated(as: .transaction))
                return false
            case .invalid(let reason):
                Logger.shared.info("\(Constants.logTag) Automatic occurrence \(id) of rule \(rule.id) isn't valid (\(reason)); saving a draft")
                return await saveDraft(of: rule, on: day, id: id, kind: .draftFallback, report: &report)
            case .documentUnavailable:
                Logger.shared.info("\(Constants.logTag) Document closed during the run: shared rules wait for the next run")
                context.stopsSharedWrites = true
                report.skippedSharedRules = true
                return false
            case .cancelled:
                Logger.shared.info("\(Constants.logTag) Cancelled while saving automatic occurrence \(id) of rule \(rule.id); the next run goes on")
                report.wasCancelled = true
                return false
            case .failed(let error):
                Logger.shared.error("\(Constants.logTag) Can't save automatic occurrence \(id) of rule \(rule.id): \(error)")
                deps.analytics.trackError(layer: .domain, error: error, entityType: .transaction, operation: .create)
                report.failedOccurrences += 1
                return false
            }
        }
        return await saveDraft(of: rule, on: day, id: id, kind: .draft, report: &report)
    }

    func saveDraft(
        of rule: RecurringRule,
        on day: CalendarDay,
        id: String,
        kind: AnalyticsRecurringOccurrenceKind,
        report: inout RecurringOccurrencesReport
    ) async -> Bool {
        let draft = TransactionDraft(
            transaction: rule.occurrenceTransaction(
                on: day,
                isDraft: true,
                createdBy: deps.currentUserName,
                timeZone: deps.clock.calendar.timeZone
            ),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: rule.id, occurrenceDay: day),
            createdAt: deps.clock.now
        )
        do {
            try await deps.draftRepository.saveDraft(draft)
        } catch is CancellationError {
            Logger.shared.info("\(Constants.logTag) Cancelled while saving draft \(id) of rule \(rule.id); the next run goes on")
            report.wasCancelled = true
            return false
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't save draft \(id) of rule \(rule.id): \(error)")
            deps.analytics.trackError(layer: .localStore, error: error, entityType: .transaction, operation: .create)
            report.failedOccurrences += 1
            return false
        }
        report.draftsCreated.append(id)
        deps.analytics.track(.recurringOccurrenceCreated(as: kind))
        return true
    }

    func createTransaction(
        of rule: RecurringRule,
        on day: CalendarDay,
        id: String,
        context: inout GenerationContext
    ) async -> AutomaticOutcome {
        do {
            let references = try await context.references(deps: deps)
            guard let accountId = rule.accountId, references.accountIds.contains(accountId) else {
                return .invalid("account gone")
            }
            guard references.categoryIds.contains(rule.categoryId) else { return .invalid("category gone") }
            let transaction = rule.occurrenceTransaction(
                on: day,
                isDraft: false,
                createdBy: rule.createdBy,
                timeZone: deps.clock.calendar.timeZone
            )
            try await deps.createTransactionUseCase.execute(transaction: transaction)
            return .created
        } catch is CancellationError {
            return .cancelled
        } catch let error as TransactionError {
            return .invalid("\(error)")
        } catch is DocumentUnavailableError {
            return .documentUnavailable
        } catch {
            return .failed(error)
        }
    }
}

// MARK: - Run state

/// What one run learns once and reuses.
private struct GenerationContext {
    let today: CalendarDay
    let isDocumentAvailable: Bool
    /// The document closed during the run: no more shared writes until the next one.
    var stopsSharedWrites = false
    private var cachedReferences: (accountIds: Set<String>, categoryIds: Set<String>)?

    init(
        today: CalendarDay,
        isDocumentAvailable: Bool
    ) {
        self.today = today
        self.isDocumentAvailable = isDocumentAvailable
    }

    /// The ids of existing accounts and categories, read on first use (automatic rules only).
    mutating func references(deps: RecurringOccurrencesRunnerDeps) async throws -> (accountIds: Set<String>, categoryIds: Set<String>) {
        if let cachedReferences { return cachedReferences }
        let references = (
            accountIds: try await deps.accountIds(),
            categoryIds: try await deps.categoryIds()
        )
        cachedReferences = references
        return references
    }
}

private enum AutomaticOutcome {
    case created
    /// Not valid as a transaction (validation, or a reference is gone): becomes a draft.
    case invalid(String)
    case documentUnavailable
    case cancelled
    case failed(Error)
}
