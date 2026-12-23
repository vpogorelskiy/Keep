---
id: KEEP-150
title: 'Android recurring reminders: notification scheduling and permissions'
status: To Do
assignee: []
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-23T09:57:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-137
  - KEEP-146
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
- [ ] #1 A recurring rule with a reminder posts a notification on Android at the scheduled time, also after a reboot
- [ ] #2 Tapping it opens the same destination as on iOS
- [ ] #3 Denied notification permission shows a defined state with a link to settings; unit tests cover the scheduling from the shared domain
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
