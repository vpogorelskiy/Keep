import Analytics
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import TransactionsApi

@MainActor
public protocol RecurringReminderSchedulerDeps {
    var recurringRuleRepository: RecurringRuleRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var reminderNotificationCenter: RecurringReminderNotificationCentering { get }
    var notificationAuthorization: any NotificationAuthorizing { get }
    var clock: RecurringClock { get }
    var analytics: any AnalyticsService { get }
    var notificationCenter: NotificationCenter { get }
    /// The report of each generator run that completes, from the call on.
    func occurrencesRunCompletions() -> AsyncStream<RecurringOccurrencesReport>
    /// A value each time the app returns to the foreground, from the call on.
    func willEnterForeground() -> AsyncStream<Void>
    /// A value each time the clock or the day changed significantly, from the call on.
    func significantTimeChanges() -> AsyncStream<Void>
    /// Whether the transaction with `id` was deleted in the document (tombstoned).
    func isTransactionDeleted(id: String) async throws -> Bool
    func categories() async throws -> [SpendingCategory]
}

/// Schedules the due-day reminders of recurring rules (`RecurringRemindersScheduling`).
///
/// Started from `AppLaunchTasks.run()`.
@MainActor
public final class RecurringReminderScheduler: RecurringRemindersScheduling {
    public typealias Deps = RecurringReminderSchedulerDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    deinit {
        readers.forEach { $0.cancel() }
    }

    // MARK: - Public Methods

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        readers = [
            requestReschedule(after: deps.willEnterForeground()),
            requestReschedule(after: deps.significantTimeChanges()),
            requestReschedule(after: deps.notificationCenter.events(named: .NSSystemTimeZoneDidChange)),
            requestReschedule(after: deps.occurrencesRunCompletions()),
            requestReschedule(after: deps.recurringRuleRepository.rulesUpdates()),
            requestReschedule(after: deps.recurringReminderRepository.remindersUpdates())
        ]
        requestReschedule()
    }

    public func rescheduleNow() async {
        requestReschedule()
        await loop?.value
    }

    public func permission() async -> RecurringReminderPermission {
        RecurringReminderPermission(await deps.notificationAuthorization.permission())
    }

    public func permissionUpdates() -> AsyncStream<RecurringReminderPermission> {
        permissionReads.events()
    }

    @discardableResult
    public func requestPermission() async -> RecurringReminderPermission {
        await deps.notificationAuthorization.requestFullPermissionIfNeeded()
        await rescheduleNow()
        return await permission()
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let permissionReads = EventBroadcast<RecurringReminderPermission>()
    private var readers: [Task<Void, Never>] = []
    private var isStarted = false
    /// A trigger arrived that the current (or next) reschedule hasn't covered yet.
    private var needsRun = false
    private var loop: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        /// iOS keeps 64 pending requests per app; the rest is left for Siri draft notifications.
        static let maxPendingReminders = 60
        /// Upcoming reminders per rule, so a rule keeps reminding after one fires while the app stays
        /// closed (rescheduling only happens when it runs).
        static let remindersPerRule = 7
        /// Occurrences looked at per rule before giving up (skipped days, a time already past).
        static let maxCandidatesPerRule = 64
        static let minutesPerHour = 60
        static let logTag = "[RecurringReminders]"
    }
}

// MARK: - Private Methods

private extension RecurringReminderScheduler {
    /// Reads `triggers` and requests a reschedule for each.
    func requestReschedule<Trigger: Sendable>(after triggers: AsyncStream<Trigger>) -> Task<Void, Never> {
        Task { [weak self] in
            for await _ in triggers {
                self?.requestReschedule()
            }
        }
    }

    /// Coalesces triggers: one loop runs while triggers keep arriving.
    ///
    /// So a burst (a sync touching rules and reminders, a generator run, the foreground) makes one more
    /// reschedule, not one each.
    func requestReschedule() {
        needsRun = true
        guard loop == nil else { return }
        loop = Task { [weak self] in
            await self?.rescheduleWhileNeeded()
        }
    }

    func rescheduleWhileNeeded() async {
        while needsRun {
            needsRun = false
            await reschedule()
        }
        loop = nil
    }

    /// Replaces this scheduler's pending notifications with the reminders due now. When the rules
    /// can't be read, the pending ones stay as they are until the next trigger.
    func reschedule() async {
        let center = deps.reminderNotificationCenter
        let pending = await center.pendingRequestIdentifiers().filter(RecurringReminderNotification.isReminder)
        let permission = await deps.notificationAuthorization.permission()
        permissionReads.send(RecurringReminderPermission(permission))
        guard permission.canDeliver else {
            Logger.shared.info("\(Constants.logTag) Notifications aren't allowed (\(permission)); no reminders scheduled")
            if !pending.isEmpty { center.removePendingRequests(identifiers: pending) }
            return
        }
        let requests: [RecurringReminderRequest]
        do {
            requests = try await makeRequests()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't read rules or reminders; pending reminders kept: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .read)
            return
        }
        let identifiers = Set(requests.map(\.identifier))
        let stale = pending.filter { !identifiers.contains($0) }
        if !stale.isEmpty { center.removePendingRequests(identifiers: stale) }
        var failedIdentifiers: [String] = []
        var firstError: Error?
        for request in requests {
            do {
                try await center.add(request)
            } catch {
                failedIdentifiers.append(request.identifier)
                firstError = firstError ?? error
            }
        }
        // Once per run: when the center refuses one request it usually refuses them all.
        if let firstError {
            Logger.shared.error("\(Constants.logTag) Can't schedule \(failedIdentifiers.count) of \(requests.count) reminders (\(failedIdentifiers)): \(firstError)")
            deps.analytics.trackError(layer: .domain, error: firstError, entityType: .recurringRule, operation: .create)
        }
    }

    /// The next reminders (up to 7 each) of every rule whose reminder is on, soonest first, at most 60.
    func makeRequests() async throws -> [RecurringReminderRequest] {
        let reminders = try await deps.recurringReminderRepository.getReminders().filter(\.isEnabled)
        guard !reminders.isEmpty else { return [] }
        let rules = try await deps.recurringRuleRepository.getRules()
        let rulesById = Dictionary(rules.map { ($0.id, $0) }) { first, _ in first }
        var upcoming: [UpcomingReminder] = []
        for reminder in reminders {
            guard let rule = rulesById[reminder.ruleId] else { continue }
            upcoming += await nextReminders(of: rule, timeOfDayMinutes: reminder.timeOfDayMinutes)
        }
        guard !upcoming.isEmpty else { return [] }
        upcoming.sort { $0.fireDate != $1.fireDate ? $0.fireDate < $1.fireDate : $0.rule.id < $1.rule.id }
        if upcoming.count > Constants.maxPendingReminders {
            Logger.shared.info("\(Constants.logTag) \(upcoming.count) reminders due; scheduling the first \(Constants.maxPendingReminders)")
        }
        let categories = try await deps.categories()
        return upcoming.prefix(Constants.maxPendingReminders).map { item in
            RecurringReminderRequest(
                reference: RecurrenceReference(ruleId: item.rule.id, occurrenceDay: item.day),
                body: body(of: item.rule, categories: categories),
                dateComponents: item.components,
                fireDate: item.fireDate
            )
        }
    }

    /// The rule's next occurrences (up to `remindersPerRule`).
    ///
    /// On or after today and its first generated day that aren't skipped, whose reminder time is still ahead,
    /// and, for today, that aren't handled yet. Looks at no more than `maxCandidatesPerRule` occurrences, and
    /// none after the end date.
    func nextReminders(
        of rule: RecurringRule,
        timeOfDayMinutes: Int
    ) async -> [UpcomingReminder] {
        guard rule.isSupported, let schedule = rule.schedule else {
            // A rule from a newer app or a damaged file isn't scheduled, so it has no reminders.
            Logger.shared.info("\(Constants.logTag) Rule \(rule.id) can't be scheduled (unsupported); no reminders")
            return []
        }
        let today = deps.clock.today
        guard !rule.isEnded(asOf: today) else { return [] }
        var result: [UpcomingReminder] = []
        var from = max(today, rule.generateFrom, rule.startDate)
        for _ in 0..<Constants.maxCandidatesPerRule {
            guard result.count < Constants.remindersPerRule,
                  let day = schedule.nextOccurrence(onOrAfter: from)
            else { return result }
            from = day.adding(days: 1)
            guard !rule.skippedDates.contains(day) else { continue }
            let components = DateComponents(
                year: day.year,
                month: day.month,
                day: day.day,
                hour: timeOfDayMinutes / Constants.minutesPerHour,
                minute: timeOfDayMinutes % Constants.minutesPerHour
            )
            guard let fireDate = deps.clock.calendar.date(from: components), fireDate > deps.clock.now else { continue }
            if day == today, await isHandled(rule, on: day) { continue }
            result.append(UpcomingReminder(rule: rule, day: day, fireDate: fireDate, components: components))
        }
        if result.isEmpty {
            Logger.shared.info("\(Constants.logTag) Rule \(rule.id): no reminder within \(Constants.maxCandidatesPerRule) occurrences")
        }
        return result
    }

    /// Whether today's occurrence needs no reminder: deleted after confirming, or (draft rules)
    /// already confirmed. An automatic rule's transaction exists by design, so it is still reminded.
    func isHandled(
        _ rule: RecurringRule,
        on day: CalendarDay
    ) async -> Bool {
        let id = rule.occurrenceId(on: day)
        do {
            if try await deps.isTransactionDeleted(id: id) { return true }
        } catch {
            // Without an open document the check answers false rather than throwing, so this is a real
            // read error: remind rather than miss the occurrence.
            Logger.shared.error("\(Constants.logTag) Can't check whether \(id) was deleted; reminding: \(error)")
            deps.analytics.trackError(layer: .automerge, error: error, entityType: .transaction, operation: .read)
        }
        guard !rule.addAutomatically else { return false }
        do {
            return try await !deps.getTransactionsUseCase.execute(ids: [id]).isEmpty
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't look up occurrence \(id); reminding: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .transaction, operation: .read)
            return false
        }
    }

    /// "Rent is due today". An unnamed rule uses its category's name, then its type. The amount is
    /// left out by decision.
    func body(
        of rule: RecurringRule,
        categories: [SpendingCategory]
    ) -> String {
        let trimmedName = rule.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = !trimmedName.isEmpty
            ? trimmedName
            : categories.first { $0.id == rule.categoryId }?.name ?? Strings.Common.typeName(rule.type.storedValue)
        return Strings.Recurring.reminderDue(name)
    }
}

/// One upcoming reminder of a rule, before its text is made.
private struct UpcomingReminder {
    let rule: RecurringRule
    let day: CalendarDay
    let fireDate: Date
    let components: DateComponents
}

private extension RecurringReminderPermission {
    init(_ permission: NotificationPermission) {
        self = switch permission {
        case .allowed, .quiet: .allowed
        case .notDetermined: .notDetermined
        case .denied: .denied
        }
    }
}
