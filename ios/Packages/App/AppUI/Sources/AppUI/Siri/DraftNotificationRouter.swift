import CoreDomain
import CoreUtilities
import Foundation
import Observation
import RecurringApi
import StorageApi
import UserNotifications

/// What a tapped notification opens in the transaction form: a Siri or Apple Pay entry is always a draft.
typealias NotificationTarget = RecurringReminderTarget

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
    var resolveRecurringReminderUseCase: any ResolveRecurringReminderUseCase { get }
    var documentAvailability: DocumentAvailability { get }
}

/// The notification center delegate.
///
/// Shows notifications while the app is open, and turns a tap on a Siri draft notification or a recurring
/// reminder into what to open. `MainTabView` opens it in the transaction form on the Transactions tab.
///
/// A reminder carries its rule and day; ``ResolveRecurringReminderUseCase`` says what it opens.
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
            resolveTask = Task { [weak self, deps] in
                guard let target = await deps.resolveRecurringReminderUseCase.execute(reference: reference) else { return }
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
