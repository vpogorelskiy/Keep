#if SKIP
import android.content.Context
import Foundation
import SwiftUI

/// Android's alarms, notifications and their permission, called from native Swift.
///
/// `ReminderAlarms.kt` has the calls; here an exception becomes a text that native Swift can log. Call it on the main
/// thread.
public final class ReminderBridge: @unchecked Sendable {
    public init() {}

    /// Such as "Europe/Berlin".
    public func timeZone() -> String {
        java.util.TimeZone.getDefault().getID()
    }

    /// Returns why the alarm couldn't be set, or nil.
    public func setAlarm(_ atMillis: Int64) -> String? {
        do {
            ReminderAlarms.set(context, atMillis)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func cancelAlarm() {
        ReminderAlarms.cancel(context)
    }

    public func updateChannel(_ name: String) {
        ReminderAlarms.updateChannel(context, name)
    }

    /// Returns why the notification couldn't be shown, or nil.
    public func post(
        _ identifier: String,
        text: String,
        ruleId: String,
        day: String
    ) -> String? {
        do {
            ReminderAlarms.post(context, identifier, text, ruleId, day)
            return nil
        } catch {
            return reason(error)
        }
    }

    public func isGranted() -> Bool {
        ReminderAlarms.isGranted(context)
    }

    public func isTurnedOff() -> Bool {
        ReminderAlarms.isTurnedOff(context)
    }

    /// Whether the prompt was answered on this installation. A backup restored on another phone doesn't count.
    public func wasAsked() -> Bool {
        preferences.getLong(Self.askedKey, Int64(0)) == installedAt
    }

    /// Asks for the permission. Returns why it couldn't, or nil when `onResult` will be called, once: with 1 when
    /// notifications are allowed, 0 when not, or -1 when the prompt was gone before an answer.
    public func request(onResult: @escaping (Int) -> Void) -> String? {
        guard let activity = UIApplication.shared.androidActivity else { return "The app has no activity" }
        do {
            let prompt = NotificationPermissionPrompt(activity) { answer in
                if answer >= 0 {
                    self.preferences.edit().putLong(Self.askedKey, self.installedAt).apply()
                }
                onResult(answer)
            }
            prompt.show()
            return nil
        } catch {
            return reason(error)
        }
    }

    private static let askedKey = "notificationsAskedInInstallation"

    private var context: Context {
        ProcessInfo.processInfo.androidContext.applicationContext
    }

    private var preferences: android.content.SharedPreferences {
        context.getSharedPreferences("keep_notifications", Context.MODE_PRIVATE)
    }

    private var installedAt: Int64 {
        context.packageManager.getPackageInfo(context.packageName, 0).firstInstallTime
    }

    private func reason(_ error: Error) -> String {
        (error as? ErrorException)?.cause?.toString() ?? "\(error)"
    }
}
#endif
