import CoreDomain
import CoreUtilities
import FactoryKit
import RecurringApi
import Observation
import SkipFuse

/// A tapped reminder on its way to `MainTabView`: Android's counterpart of iOS's `DraftNotificationRouter`.
@MainActor
@Observable
final class ReminderTapRouter {
    // MARK: - Public Variables

    /// What the tapped reminder opens, until `MainTabView` opens it. Behind App lock that is after the unlock.
    private(set) var targetToOpen: RecurringReminderTarget?

    // MARK: - Public Methods

    /// Finds what the reminder opens; the latest tap wins over one still being resolved.
    func open(_ reference: RecurrenceReference) {
        resolveTask?.cancel()
        resolveTask = Task { [weak self] in
            let target = await Container.shared.resolveRecurringReminderUseCase().execute(reference: reference)
            // Nothing to open: the use case has logged why.
            guard let target else { return }
            guard !Task.isCancelled else {
                CoreUtilities.Logger.shared.info("[Reminders] A newer tap replaced the one on rule \(reference.ruleId)")
                return
            }
            self?.targetToOpen = target
        }
    }

    func targetOpened() {
        targetToOpen = nil
    }

    // MARK: - Private Variables

    @ObservationIgnored private var resolveTask: Task<Void, Never>?
}
