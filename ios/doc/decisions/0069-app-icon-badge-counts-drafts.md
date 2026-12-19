# 0069. The app icon badge counts the drafts waiting for review (2026-12-15)

Status: Accepted (KEEP-184). Builds on 0036 (Siri drafts and the notification permission) and 0037 (drafts are
local-only).

**Decision:**
- Keep's icon shows the number of drafts waiting for review (`TransactionDraft`: Siri entries, Apple Pay
  payments, recurring occurrences that fell due). It counts **every** draft, whatever the Transactions list's
  account or category filter shows, and it's cleared when none are left.
- The badge needs no new permission prompt. `.badge` is part of both existing requests
  (`UserNotificationDraftNotifier.requestQuietPermissionIfNeeded` / `requestFullPermissionIfNeeded`). iOS shows
  no badges under provisional (quiet) authorization, so the badge appears once the user grants full
  notifications: the first in-app voice capture (0036) or the first recurring reminder (KEEP-077).
- There's no in-app switch. iOS Settings › Notifications › Keep › Badges is the only one.
- `DraftBadgeUpdater` (Transactions, behind `DraftBadgeUpdating` in TransactionsApi) sets the count through
  `AppBadgeSetting` (CoreUtilities, `UNUserNotificationCenter.setBadgeCount`). It follows `ObserveDraftsUseCase`,
  skips repeated counts and writes one count at a time. It sets the last count again each time the app becomes
  active, because iOS drops a count set while badges weren't allowed. Integration registers it, with
  `SilentBadgeSetter` under UI tests. `AppLaunchTasks.run()` starts it before its first `await`, so it also runs
  in a background launch for an App Intent (Siri, Apple Pay).
- `DraftRepository.draftsPublisher` starts with the stored drafts and never publishes an empty placeholder
  before its first read. Otherwise the badge would drop to 0 for a moment at every launch.
- A failed `setBadgeCount` is logged and nothing more: the next change or activation sets the count again.

**Why:** Siri and Wallet drafts are saved while the app is closed, and their notifications are quiet or already
dismissed, so drafts pile up unseen. A badge reminds the user without opening the app, and it fits the privacy
principle: it's computed on the device from local data and nothing new is collected or sent.

**Rejected alternatives:**
- A separate prompt for badges: one more permission alert for a reminder. The user decided against a new prompt.
- An in-app toggle: it would duplicate the iOS Settings switch and need its own state and UI.
- `content.badge` on each draft notification: the number goes stale when a draft is confirmed or deleted
  in the app. It also misses drafts that post no notification (notifications off, recurring drafts made
  at launch).
- Counting only the drafts the list shows under its current filter: the badge is outside any screen. A filter
  that hides a draft doesn't make it reviewed.
- Starting the updater from a screen (the Transactions list): App Intents save drafts in background launches
  where no screen is built.

**Consequence:**
- A recurring occurrence that falls due while the app isn't running becomes a draft, and reaches the badge, only
  when the app next runs (`RecurringOccurrencesRunner`). A badge on the reminder notification could close that
  gap later.
- The privacy policy doesn't change. The Android app (later) shows the same count through its launcher, which
  takes badges from notification channels.
