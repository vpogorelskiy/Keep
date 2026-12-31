import CoreDomain
import CoreUtilities
import FactoryKit
import Foundation
import SkipFuse

/// Recurring reminders as the app's Kotlin code (`ReminderAlarms.kt`, `Main.kt`) sees them (ADR 0091).
///
/// Every call comes from the main thread. An alarm or a restart can start the process for it, without an activity and
/// without the launch work: only the pending reminders' file is read then.
/* SKIP @bridge */public final class KeepReminders: Sendable {
    /* SKIP @bridge */public static let shared = KeepReminders()

    private init() {}

    /// Posts what is due and sets the next alarm.
    /* SKIP @bridge */public func refresh() {
        MainActor.assumeIsolated { Container.shared.androidReminderCenter().refresh() }
    }

    /// The same after the clock or the time zone changed; a running app also works out its reminders again.
    /* SKIP @bridge */public func clockDidChange() {
        MainActor.assumeIsolated {
            NSTimeZone.resetSystemTimeZone()
            Container.shared.androidReminderCenter().refresh()
            clockChanges.send(())
        }
    }

    /// A tap on the reminder of a rule's occurrence.
    /* SKIP @bridge */public func open(_ ruleId: String, _ day: String) {
        guard let occurrenceDay = CalendarDay(string: day) else {
            CoreUtilities.Logger.shared.error("[Reminders] A tapped reminder has no valid day: \(day)")
            return
        }
        CoreUtilities.Logger.shared.info("[Reminders] Tapped: rule \(ruleId), \(day)")
        MainActor.assumeIsolated {
            Container.shared.reminderTapRouter()
                .open(RecurrenceReference(ruleId: ruleId, occurrenceDay: occurrenceDay))
        }
    }

    let clockChanges = EventBroadcast<Void>()
}
