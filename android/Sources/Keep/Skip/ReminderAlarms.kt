package keep.module

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

/// Wakes the app for its reminders: when an alarm fires, and when Android has dropped or moved the alarms (a restart, an
/// update of the app, a changed clock or time zone). What to do then is decided in Swift (`AndroidReminderCenter`).
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        Log.i("Keep", "[Reminders] ${intent.action}")
        when (intent.action) {
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> KeepReminders.shared.clockDidChange()
            else -> KeepReminders.shared.refresh()
        }
    }
}

/// `AlarmManager` and `NotificationManager` for recurring reminders (ADR 0091).
internal object ReminderAlarms {
    /// Android 12 and later make a shorter window this long.
    private const val WINDOW_MILLIS = 10 * 60 * 1000L
    private const val ACTION_WINDOW = "keep.reminder.WINDOW"
    private const val ACTION_IDLE = "keep.reminder.IDLE"
    private const val EXTRA_RULE = "keep.reminder.rule"
    private const val EXTRA_DAY = "keep.reminder.day"
    private const val ICON_META_DATA = "keep.reminder.icon"
    const val CHANNEL = "recurring-reminders"

    private val handler = Handler(Looper.getMainLooper())
    private val timer = Runnable { KeepReminders.shared.refresh() }

    /// One moment, set in three ways; whichever comes first posts the reminder, and the others find nothing to do.
    ///
    /// The window alarm is on time to 10 minutes, but waits while an unused phone is in Doze. The other alarm reaches a
    /// phone in Doze, up to an hour late. The timer is on time as long as the process lives. None needs a permission.
    fun set(context: Context, atMillis: Long) {
        val manager = context.getSystemService(AlarmManager::class.java)
        manager.setWindow(AlarmManager.RTC_WAKEUP, atMillis, WINDOW_MILLIS, alarm(context, ACTION_WINDOW))
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMillis, alarm(context, ACTION_IDLE))
        handler.removeCallbacks(timer)
        handler.postDelayed(timer, maxOf(0L, atMillis - System.currentTimeMillis()))
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java)
        manager.cancel(alarm(context, ACTION_WINDOW))
        manager.cancel(alarm(context, ACTION_IDLE))
        handler.removeCallbacks(timer)
    }

    private fun alarm(context: Context, action: String): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, ReminderReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    /// Creates the channel, or gives it its name in the app's language.
    fun updateChannel(context: Context, name: String) {
        context.getSystemService(NotificationManager::class.java)
            .createNotificationChannel(NotificationChannel(CHANNEL, name, NotificationManager.IMPORTANCE_DEFAULT))
    }

    fun isGranted(context: Context): Boolean = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /// Whether the user turned off the app's notifications, or only this channel, in Android's settings.
    fun isTurnedOff(context: Context): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return true
        val channel = context.getSystemService(NotificationManager::class.java).getNotificationChannel(CHANNEL)
        return channel?.importance == NotificationManager.IMPORTANCE_NONE
    }

    /// Shows a reminder. The text has no amount. Whether it shows on the phone's lock screen is the phone's setting for
    /// sensitive notifications, which `VISIBILITY_PRIVATE` follows.
    fun post(context: Context, identifier: String, text: String, ruleId: String, day: String) {
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(icon(context))
            .setContentTitle(text)
            .setStyle(NotificationCompat.BigTextStyle())
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setContentIntent(tap(context, identifier, ruleId, day))
            .setAutoCancel(true)
            // A group of its own: Android bundles ungrouped notifications, and a tap on a bundle only starts the app.
            .setGroup(identifier)
            .build()
        context.getSystemService(NotificationManager::class.java).notify(identifier, 0, notification)
    }

    /// Opens the app where it is, or starts it. The address keeps the intents of two reminders apart.
    private fun tap(context: Context, identifier: String, ruleId: String, day: String): PendingIntent {
        val intent = checkNotNull(context.packageManager.getLaunchIntentForPackage(context.packageName)) { "No launcher activity" }
        intent.data = Uri.fromParts("keep-reminder", identifier, null)
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        intent.putExtra(EXTRA_RULE, ruleId)
        intent.putExtra(EXTRA_DAY, day)
        return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun icon(context: Context): Int = context.packageManager
        .getApplicationInfo(context.packageName, PackageManager.GET_META_DATA)
        .metaData.getInt(ICON_META_DATA)

    /// Hands a tap on a reminder to the app. An activity that Android starts again, from the recents screen or with its
    /// saved state, still has the intent of the first start: that was no tap.
    fun open(intent: Intent?, isRestart: Boolean) {
        val ruleId = intent?.getStringExtra(EXTRA_RULE) ?: return
        val day = intent.getStringExtra(EXTRA_DAY) ?: return
        if (isRestart || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        KeepReminders.shared.open(ruleId, day)
    }
}

/// For `MainActivity`, which is in the app module.
fun openReminder(intent: Intent?, isRestart: Boolean) = ReminderAlarms.open(intent, isRestart)
