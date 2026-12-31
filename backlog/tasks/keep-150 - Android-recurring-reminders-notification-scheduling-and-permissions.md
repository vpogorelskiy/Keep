---
id: KEEP-150
title: 'Android recurring reminders: notification scheduling and permissions'
status: Done
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-31T09:12:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-137
  - KEEP-146
references:
  - https://github.com/vpogorelskiy/Keep/pull/41
type: feature
project: android
ordinal: 27000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
Recurring-transaction reminders fire on Android at the same moments as on iOS (`UNCalendarNotificationTrigger` there), scheduled by the shared Recurring domain through the scheduler seam from KEEP-137.

### Scope
- **Scheduler:** the Android implementation of the reminder-scheduler protocol uses AlarmManager (exact alarms only if needed; prefer inexact windows to avoid the `SCHEDULE_EXACT_ALARM` permission) or WorkManager; decide in the plan. Reschedule after a reboot (`RECEIVE_BOOT_COMPLETED`) and after a time-zone change.
- **Permission:** `POST_NOTIFICATIONS` (Android 13+), asked in context when the user turns reminders on, as on iOS. Show a denied state with a link to system settings.
- **Tap action:** opening the reminder goes to the same place as on iOS (the draft or the rule).
- **Notification channel** with a localized name.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A recurring rule with a reminder posts a notification on Android at the scheduled time, also after a reboot
- [x] #2 Tapping it opens the same destination as on iOS
- [x] #3 Denied notification permission shows a defined state with a link to settings; unit tests cover the scheduling from the shared domain
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
**Approach.** The shared `RecurringReminderScheduler` decides what is reminded and when; Android gets the pieces behind KEEP-137's seam. Decision record: ADR 0091.

1. **Shared (Recurring, both platforms)**
   - `ResolveRecurringReminderUseCase` (RecurringApi, implemented in Recurring): what a tapped reminder opens (generator run, then draft, else transaction, else unavailable; nothing while the space can't be opened). Moved out of iOS's `DraftNotificationRouter`, so both apps open the same thing. The router keeps its behavior.
   - `RecurringRemindersScheduling.permissionUpdates()`: the permission each time the scheduler read it again. The reminder section follows it instead of `scenePhase`: behind App lock the views stand still, so a scene phase that goes active, background, active is no change for `.task(id:)` and the red footnote would stay after a trip to the settings.
   - `RepeatSettingsSection.openNotificationSettings()` goes through `UIApplication.open`; Android wording for the two notifications-off texts.
2. **`android/Sources/ReminderAlarms`** (plain Swift, tested in CI like SpeechInput): `AndroidReminderCenter`, the `RecurringReminderNotificationCentering` over a small `ReminderAlarmService`. It keeps the reminders in a file, sets one alarm for the earliest, posts what is due when it fires and sets the next. Permission mapping is there too.
3. **App:** Kotlin for AlarmManager, the notification with its channel and icon, the receiver (alarm, boot, time, time zone, update), the POST_NOTIFICATIONS prompt; a tap router; wiring in `Composition/` and `AndroidLaunchTasks`; the row shows.
4. Docs: ADR 0091, android/README.md, ARCHITECTURE, UI_STRUCTURE, Recurring README, lint lists. Privacy policy check.

**Alarms.** For the earliest reminder: `setWindow` with the 10-minute minimum, and `setAndAllowWhileIdle` for a phone in Doze, which holds window alarms back. The first one posts, the second finds nothing left. No exact-alarm permission. While the process lives a timer posts on time.

**Failure paths**
- Rules or reminders can't be read: pending ones stay (existing, logged and tracked).
- The reminder file can't be written: `add` throws, the scheduler logs and tracks it. A failed removal is logged; the list in memory is right while the process lives.
- The reminder file can't be read: logged, start with none; the next launch or foreground fills it again.
- An alarm can't be set: `add` throws (logged, tracked).
- Notifications off (permission, the app's switch or the channel): the existing red footnote and alert; a reminder that falls due is dropped and logged.
- The prompt can't be shown or the activity goes away: logged, counts as not asked.
- The phone was off or the alarm late: posted while the due day lasts (plus one hour), dropped and logged after that, because the text says "today".
- The settings can't be opened: logged.
- A tap on a reminder whose rule or occurrence is gone: the existing toast "Couldn't open this transaction". Space unavailable: nothing opens, logged.
- Force stop: Android removes the alarms and starts nothing until the user opens Keep; the launch sets them again.

**Tests per AC**
- #1: `AndroidReminderCenterTests` (what is posted, when, after a restart, a time-zone change, late, removal, write failure); emulator: a real reminder, reboot, time-zone change, clock change, app update, delete, force stop.
- #2: `ResolveRecurringReminderUseCaseTests` on both platforms (draft, transaction, unavailable, cancelled, space unavailable), `DraftNotificationRouterTests` stay green; emulator: cold tap, warm tap, tap with App lock.
- #3: `RepeatSettingsViewModelTests` (existing denied states, permission updates), `RecurringReminderSchedulerTests` on both platforms, permission mapping tests; emulator: deny, Open Settings, allow, return, with and without App lock.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Decisions (ADR 0091 has the reasons and rejected alternatives): inexact alarms, no exact-alarm permission; up to about 10 minutes late on a phone in use, about an hour in Doze, longer with battery saver or a maker's own battery manager. Text on the phone's lock screen: "Rent is due today", no amount, shown or hidden by the phone's setting for sensitive notifications; iOS does the same with Show Previews, and App lock changes it on neither. After a force stop nothing is posted until Keep is opened.
Rejected: a WorkManager schedule (SkipUI's notification center), the scheduling rules in Kotlin, asking for the permission at launch (iOS asks when Remind me is first turned on).
Privacy policy: checked, its line on notifications ("created on your device") is true for Android as well; no change in any language.
A rule has no "pause": Remind me off, an end date and deleting are what stops its reminders.
KeepApp.onStop posted a notification name that only exists on Android, so the module did not compile for iOS (from KEEP-149; the Gradle build logs it and goes on). Guarded with #if os(Android) here, one line.

Checked on the emulator (API 34, debug build), 2026-12-31:
- AC #1: reminder at 9:00 after a reboot without opening Keep, into a dead process: posted once, 201 s late. With Keep running: 0 s. In forced Doze: 67 s late, phone still idle (the window alarm had been pushed back about an hour, so the second alarm is needed). Time-zone change (New York and back) keeps 9:00 local; clock change, app update: alarms set again. Remind me off, a new time and deleting the rule: the alarms follow, the file is empty after a delete. Force stop: no alarm left, nothing posted; opening Keep posted the reminder of that day and set the next.
- AC #2: cold tap, warm tap over an open Add form, over Settings, and with App lock on (warm and with the process killed): the draft form opens on Transactions, after the unlock when locked. Deleted rule: the toast.
- AC #3: prompt on the first Remind me; denied: red footnote, alert with Open Settings, which opens the notification settings of Keep; allowed there and back: the footnote is gone, also behind App lock.
- Lock screen of the phone: the text with "show sensitive notifications" on, only "Keep" with it off.
Found and fixed on the way: a tap kept an already open form (sheet identity); Android bundles two or more reminders and a tap on the bundle only starts the app (each reminder is its own group now); the toast of the Android tab view was squeezed to its icon (since KEEP-144).
Follow-up, both platforms: the toast "Couldn't open this transaction" after a tap is under an open Settings or form sheet, so it is not seen there. Left as on iOS.

Tests: fastlane build, build_ui_tests and lint pass; test_package Recurring, AppUI, Integration, Transactions: 823 passed, 1 skipped; Android tests (android, Features/Recurring) on the emulator: 345 passed. DoD #2: no iOS screen changed its look; the Android row is the shared section, looked at in dark and light. The iOS UI suites were compiled, not run: they are left to the nightly, on the user's instruction.

Decision (review): a reminder that Android refuses to show is dropped and logged, not retried and not tracked. The cause (icon, channel) would be there on the next try too, and a retry could loop on past-due alarms.

Review full 2026-12-31: 0 Critical, 11 Important (4 test-gap, 3 comments, 2 silent-failure, 1 concurrency, 1 l10n), 11 Advisory; added: swift-correctness.md, resume a continuation exactly once

Final checks on 47db1b95f (origin/skip merged): android/scripts/build.sh passes; Android tests: android 148 passed; Features/Recurring failed to compile once ("no such module SwiftUI", the known failure of a package built alone) and passed on the rerun, 200 tests; fastlane build, build_ui_tests and lint pass; test_package Recurring, AppUI, Integration, Transactions: 824 passed, 1 skipped.
Also checked: after a kill, opening Keep from recents does not repeat an old tap.
PR: https://github.com/vpogorelskiy/Keep/pull/41
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): PendingReminder checks that hour and minute exist, not their range; an impossible time would silently become midnight. No producer makes one. Fix: guard the ranges in init?.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the limit "due day plus one hour" is not pinned by a test (posted at 00:59, dropped at 01:00).

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): .github/workflows/android.yml runs the android tests but not Features/Recurring, so the resolver and scheduler tests run on Android only by hand. Left out because KEEP-151 edits that file.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): RecurringRegistrationsTests (Integration) could assert that resolveRecurringReminderUseCase() resolves.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the guard that a recreated activity or a start from recents is not a tap (ReminderAlarms.kt, open) had no hand check in the notes.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the DI section of the Recurring README does not list resolveRecurringReminderUseCase.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the doc of RecurringReminderTarget.unavailable does not say that a deleted rule leads to it too.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the doc of AndroidReminderCenter.pendingRequestIdentifiers() could drop its sentence about iOS and the scheduler.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): the seam table of ADR 0081 names only UserNotificationReminderCenter; Android now has AndroidReminderCenter (ADR 0091).

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): ADR 0088 and its index row list reminders among the rows hidden on Android; a pointer to ADR 0091 would help.

---

author: @claude
created: 2026-12-31T08:47:00Z

---

Advisory (review): ADR 0091, Consequence: "wakes the app for nothing, a restart included" is ambiguous; meant is that after a force stop a restart does not start the app either.

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Android shows recurring reminders: the shared scheduler decides, the new `ReminderAlarms` module keeps them in a file and sets one inexact alarm, and a tap opens the draft or transaction as on iOS, after the unlock when App lock is on (ADR 0091). Reminders survive a restart, an update and clock or time-zone changes; they can be about 10 minutes late, about an hour in Doze, and none come after a force stop until Keep is opened. The Remind me row shows on Android, with the denied state and a working Open Settings.

What a tap opens moved into the shared `ResolveRecurringReminderUseCase`; the iOS router uses it with no change in behavior. Also fixed in the Android shell: a tap replaces an open form, and the toast of the tab view is visible.

Not proven: a real phone (Doze and battery managers of makers), only the API 34 emulator. Follow-up: on both platforms the "Couldn't open this transaction" toast is hidden under an open sheet.
<!-- SECTION:FINAL_SUMMARY:END -->
