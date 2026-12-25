---
id: KEEP-149
title: 'Android app lock: BiometricPrompt, lock overlay and FLAG_SECURE'
status: To Do
assignee: []
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-25T16:13:00Z'
labels:
  - android
  - skip
  - privacy
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-136
  - KEEP-146
references:
  - https://developer.android.com/training/sign-in/biometric-auth
type: feature
project: android
ordinal: 26000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The app lock (ADR 0035) works on Android with the same shared policy (`AppLockPolicy`: delay, when to lock).

### Scope
- **Authentication:** an androidx `BiometricPrompt` implementation behind the AppLock authentication seam, allowing biometrics or the device credential (PIN, pattern, password) as the iOS passcode fallback does.
- **Overlay:** iOS uses a separate `UIWindow`; on Android, a full-screen Compose overlay above the navigation host that blocks input until unlocked.
- **App switcher:** `FLAG_SECURE` while locked (or always while the lock is on; decide in the plan, since it also blocks screenshots) so the recents screen doesn't show data.
- **Settings:** biometric glyphs on Android come from Material (KEEP-115 mapping: fingerprint or face), not SF Symbols. Settings rows read "Biometrics" when the device type is unknown.
- **Edge cases:** no biometrics enrolled, enrollment changed, too many attempts, the app killed while locked.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 With the lock on, Android asks for biometrics or the device credential on launch and after the configured delay in the background, using the shared AppLockPolicy
- [ ] #2 While locked, no app content is visible in the recents screen or behind the overlay
- [ ] #3 No biometrics enrolled, too many attempts and cancel each lead to a defined state; the notes list what the user sees
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
