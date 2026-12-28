import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import Observation
import RecurringApi
import StorageApi
import TransactionsApi
import UserNotifications

/// What a tapped notification opens in the transaction form.
enum NotificationTarget: Equatable {
    /// A draft: a Siri entry, or a recurring occurrence waiting to be confirmed.
    case draft(id: String)
    /// A saved transaction: an automatic rule's occurrence, or one confirmed (on any device).
    case transaction(id: String)
    /// The occurrence was skipped, deleted or can't be read: "Couldn't open this transaction".
    case unavailable
}

/// A tapped notification, read from its `userInfo` (Sendable, so it can leave the delegate callback).
enum NotificationTap: Equatable, Sendable {
    case draft(id: String)
    case recurringReminder(RecurrenceReference)

    /// The tap a notification response stands for: nil for another action than opening the
    /// notification (e.g. dismissing it), or for a notification the app doesn't open anything for.
    init?(
        actionIdentifier: String,
        userInfo: [AnyHashable: Any]
    ) {
        guard actionIdentifier == UNNotificationDefaultActionIdentifier else { return nil }
        self.init(userInfo: userInfo)
    }

    /// Nil for a notification the app doesn't open anything for.
    init?(userInfo: [AnyHashable: Any]) {
        if let id = DraftNotification.draftId(from: userInfo) {
            self = .draft(id: id)
        } else if let reference = RecurringReminderNotification.reference(from: userInfo) {
            self = .recurringReminder(reference)
        } else {
            return nil
        }
    }
}

@MainActor
public protocol DraftNotificationRouterDeps {
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { get }
    var getDraftsUseCase: GetDraftsUseCase { get }
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var analytics: any AnalyticsService { get }
    var documentAvailability: DocumentAvailability { get }
}

/// The notification center delegate.
///
/// Shows notifications while the app is open, and turns a tap on a Siri draft notification or a recurring
/// reminder into what to open. `MainTabView` opens it in the transaction form on the Transactions tab.
///
/// A reminder carries its rule and day: the router runs the occurrence generator first (so the
/// occurrence exists, also on a cold launch), then opens its draft, else the transaction with its
/// occurrence id, else reports it unavailable.
///
/// While the space can't be opened (`DocumentAvailability.unavailable`), a tap opens nothing: no
/// generator run, no form, no toast, only a log entry. The recovery screen covers the app then, or
/// an automatic repair of a local file is about to reopen it.
///
/// `start()` runs from `KeepApp.init`, not `AppLaunchTasks`: the delegate must be set
/// before launch finishes, or the tap that launched the app is lost.
@MainActor
@Observable
public final class DraftNotificationRouter: NSObject {
    public typealias Deps = DraftNotificationRouterDeps

    // MARK: - Public Variables

    /// The tapped notification's target until `MainTabView` opens it.
    private(set) var targetToOpen: NotificationTarget?

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func start() {
        UNUserNotificationCenter.current().delegate = self
    }

    func targetOpened() {
        targetToOpen = nil
    }

    /// Resolves a tap; the latest tap wins over one still being resolved.
    func handle(_ tap: NotificationTap) {
        resolveTask?.cancel()
        resolveTask = nil
        if case .unavailable(let reason) = deps.documentAvailability {
            // Decided: nothing opens while the space can't be opened (see the type's doc).
            Logger.shared.info("\(Constants.logTag) \(tap) dropped: the space is unavailable (\(reason))")
            return
        }
        switch tap {
        case .draft(let id):
            targetToOpen = .draft(id: id)
        case .recurringReminder(let reference):
            resolveTask = Task { [weak self] in
                guard let target = await self?.resolve(reference) else { return }
                guard !Task.isCancelled else {
                    // A newer tap replaced this one; its own target opens instead.
                    Logger.shared.info("\(Constants.logTag) Reminder tap for rule \(reference.ruleId) on \(reference.occurrenceDay) replaced by a newer tap; dropped \(target)")
                    return
                }
                self?.targetToOpen = target
            }
        }
    }

    /// Shows a notification that arrives while the app is open as a banner and in the list.
    ///
    /// Calls `completionHandler` on the main thread, as UIKit requires.
    nonisolated func presentWhileOpen(completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async {
            completionHandler([.banner, .list])
        }
    }

    /// Handles a tap delivered on any thread: on the main thread, then calls `completionHandler` there,
    /// as UIKit requires. A nil tap (another action, or a notification that isn't ours) only completes.
    nonisolated func deliver(
        _ tap: NotificationTap?,
        completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let tap {
                    self.handle(tap)
                } else {
                    Logger.shared.info("\(Constants.logTag) Notification response ignored: not a tap on a draft or reminder")
                }
            }
            completionHandler()
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    @ObservationIgnored private var resolveTask: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[NotificationRouter]"
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension DraftNotificationRouter: UNUserNotificationCenterDelegate {
    // The completion-handler forms, not the `async` ones: Swift calls an async delegate method's
    // completion handler where the method finished, off the main thread after an `await`, and
    // UIKit then traps with "Call must be made on main thread" (crash on a notification tap).

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        presentWhileOpen(completionHandler: completionHandler)
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let tap = NotificationTap(
            actionIdentifier: response.actionIdentifier,
            userInfo: response.notification.request.content.userInfo
        )
        deliver(tap, completionHandler: completionHandler)
    }
}

// MARK: - Private Methods

private extension DraftNotificationRouter {
    /// Returns the draft to open, or `nil` when nothing opens.
    ///
    /// That is the case when the tap was cancelled (a newer tap replaced this one), or when the space turned out
    /// to be unavailable while the generator waited for it. Nothing is reported then.
    func resolve(_ reference: RecurrenceReference) async -> NotificationTarget? {
        let report = await deps.recurringOccurrences.runNow()
        guard !Task.isCancelled else {
            Logger.shared.info("\(Constants.logTag) Reminder tap for rule \(reference.ruleId) on \(reference.occurrenceDay) cancelled during the generator run")
            return nil
        }
        if case .unavailable(let reason) = deps.documentAvailability {
            // Decided: nothing opens while the space can't be opened (see the type's doc).
            Logger.shared.info("\(Constants.logTag) Reminder tap for rule \(reference.ruleId) on \(reference.occurrenceDay) dropped: the space became unavailable (\(reason))")
            return nil
        }
        if report.failedOccurrences > 0 || report.skippedSharedRules {
            Logger.shared.info("\(Constants.logTag) Generator run for a reminder tap: \(report.failedOccurrences) occurrence(s) failed to save, shared rules skipped: \(report.skippedSharedRules)")
        }
        do {
            guard let rule = try await deps.getRecurringRulesUseCase.execute(id: reference.ruleId) else {
                Logger.shared.info("\(Constants.logTag) Reminder of rule \(reference.ruleId), which is gone")
                return .unavailable
            }
            let id = rule.occurrenceId(on: reference.occurrenceDay)
            if try await deps.getDraftsUseCase.execute(id: id) != nil {
                return .draft(id: id)
            }
            if try await !deps.getTransactionsUseCase.execute(ids: [id]).isEmpty {
                return .transaction(id: id)
            }
            Logger.shared.info("\(Constants.logTag) Occurrence \(id) of rule \(rule.id) on \(reference.occurrenceDay) was skipped or deleted, or not created (failed occurrences: \(report.failedOccurrences), shared rules skipped: \(report.skippedSharedRules))")
            return .unavailable
        } catch is CancellationError {
            // A newer tap replaced this one: not a failure, and no toast.
            Logger.shared.info("\(Constants.logTag) Resolving the reminder of rule \(reference.ruleId) on \(reference.occurrenceDay) was cancelled")
            return nil
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't find the occurrence of rule \(reference.ruleId) on \(reference.occurrenceDay): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .transaction, operation: .read)
            return .unavailable
        }
    }
}
