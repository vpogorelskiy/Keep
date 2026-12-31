# 0091. Recurring reminders on Android: a file of pending reminders and inexact alarms (2026-12-31)

Status: Accepted (KEEP-150). Part of the Android plan (ADR 0080, milestone m-8). Extends ADR 0041 (reminders) and uses the seam of
ADR 0081.

**Decision:**
- **What to remind of is decided in `shared/`.** `RecurringReminderScheduler` works out the next reminders (up to 7 per rule,
  60 in all) as on iOS. `ResolveRecurringReminderUseCase` decides what a tap opens, for both apps.
- **`ReminderAlarms`, a target of `android/Package.swift`, is Android's notification center.** Android keeps no list of pending
  notifications and forgets alarms when the phone restarts, so `AndroidReminderCenter` keeps the reminders in a file and one
  alarm for the earliest. When the alarm fires, it posts what is due and sets the next one. That needs neither the space file
  nor the database, so a receiver can do it in a process that runs nothing else.
- **Alarms are inexact, and no exact-alarm permission is asked for.** The same moment is set twice: `setWindow` with 10 minutes, which
  waits while the phone is in Doze, and `setAndAllowWhileIdle`, which doesn't. The first to fire posts the reminder. A timer in
  the process covers the time Keep runs.
- **The alarm is set again after a restart, an update of Keep, and a change of the clock or the time zone.** The reminders are
  kept as wall-clock times, so 9:00 stays 9:00 in the new zone.
- **A late reminder is shown on its day, up to an hour after midnight,** and dropped after that: its text says "today".
- **The text is iOS's, without an amount, as the notification's title.** Its visibility is private: whether the lock screen of the
  phone shows it is the phone's setting for sensitive notifications, as "Show Previews" is on iOS. App lock doesn't change that, on
  either platform.
- **Each reminder is a group of its own.** Android bundles two or more ungrouped notifications of an app, and a tap on the
  bundle only starts the app, without saying which one was meant.
- **A tap waits for the unlock.** The receiver of the tap only resolves the target; `MainTabView` opens it, and its views don't
  update behind App lock (ADR 0090).
- **"Denied" is worked out.** Android doesn't say whether it was ever asked, so Keep stores that the prompt was answered, together with the
  time of the installation: a backup restored on another phone doesn't count. Notifications turned off for Keep or for the
  channel "Recurring reminders" count as denied too.

**Why:** a payment reminder has a day, not a minute. Google Play allows `USE_EXACT_ALARM` only for alarm clocks and calendars, and
`SCHEDULE_EXACT_ALARM` sends the user to a settings screen of its own for a gain of minutes.

**How late a reminder can be:** up to 10 minutes on a phone in use, and up to about an hour on one that lies unused (Doze). Battery saver,
Android's "Restricted" battery setting and some makers' own battery managers can hold it back longer, until the phone or Keep is
used.

**Rejected alternatives:**
- *SkipUI's `UNUserNotificationCenter`:* it schedules with WorkManager, which waits in Doze and in the standby buckets (up to a day for an
  app that is rarely opened). Its channel has no translated name, and it doesn't see that notifications are off for the app.
- *An exact alarm:* the permission, for minutes that don't matter here.
- *Only the window alarm, or only the idle one:* the first can wait for hours in Doze, the second may be an hour late on a phone in use.
- *One alarm per reminder:* up to 60 alarms to keep in step with the rules, where a missed cancel leaves a stale reminder.
- *Working out the reminders in the receiver:* it would open the space file or the database in the background on every alarm.
- *Hiding the text while App lock is on:* the name of the rule is all a reminder says, and iOS shows it.

**Consequence:**
- **After a force stop there are no reminders until Keep is opened.** Android removes the alarms and wakes the app for nothing, a restart
  included. Opening Keep posts what is still due that day and sets the alarm again.
- As on iOS, a rule reminds 7 times without Keep being opened, and a notification that was already shown stays when its rule is
  deleted; a tap on it says that the transaction couldn't be opened.
- A rule changed on another device is known here only when Keep runs and syncs.
