---
id: KEEP-159
title: 'Siri and Apple Pay intents: don''t wait forever for iOS''s notification settings'
status: To Do
assignee: []
created_date: '2026-12-04T12:47:00Z'
labels:
  - voice
  - apple-pay
milestone: m-4
dependencies: []
references:
  - >-
    ios/Packages/Features/VoiceInput/Sources/VoiceInput/Siri/SiriVoiceEntryRunner.swift
  - >-
    ios/Packages/Features/WalletPayments/Sources/WalletPayments/Domain/WalletPaymentNotifier.swift
  - ios/ExpenseTrackerUITests/AppIntentsUITests.swift
priority: low
type: bug
project: ios
ordinal: 104000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
The Siri and Apple Pay intents save their draft, then ask iOS for the notification settings and wait for the answer with no time limit. If iOS doesn't answer, the intent hangs until the system gives up (about 30 seconds) and reports a failure, although the draft is saved. The user may then enter the same payment again.

### Where
- Siri: `SiriVoiceEntryRunner.accepted()` waits for `draftNotificationAuthorization.permission()`. It runs after the 2.5 s answer budget, so the budget doesn't cover it.
- Apple Pay: `WalletPaymentRunner.run` waits for `walletPaymentNotifier.postPaymentSaved`, which starts with the same `permission()` call.
- Both end in `UNUserNotificationCenter.notificationSettings()` (`DraftNotifying.swift`).

### Evidence
Seen once, on 2026-12-04, on an iOS 27.2 simulator whose notification service answered no process at all. Both killed-app tests of `AppIntentsUITests` (KEEP-120) failed with `LNConnectionErrorCodeOperationFailure` (timeout). Not seen on a device. The wait is older than KEEP-120.

### Direction
Limit the wait, and treat no answer as "notifications can't be promised": Siri then says the draft will be in the app, and Apple Pay finishes without a notification. `SiriVoiceEntryRunner.firstResult(of:within:)` already races a task against a limit.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 When iOS doesn't answer the notification settings request, the Siri intent still answers within a few seconds and doesn't promise a notification
- [ ] #2 When iOS doesn't answer the notification settings request, the Apple Pay intent finishes without an error and the draft is kept
- [ ] #3 The missing answer is logged
- [ ] #4 Unit tests cover both runners with a notification permission that never answers
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
