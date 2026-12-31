---
id: KEEP-149
title: 'Android app lock: BiometricPrompt, lock overlay and FLAG_SECURE'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-31T06:25:00Z'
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

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
No approval step: the user handed milestone m-8 to the coordinator on 2026-12-30.

### Phases
1. **Move only:** `ios/Packages/Services/AppLock` to `shared/Services/AppLock` (paths in manifests, workspace, test plans).
2. **The shared package builds for Android:** gated Skip block, umbrella; `AppLockWindowPresenter`, `.appLockScene` and `LocalDeviceAuthenticator` stay iOS only; the clock counts through sleep on Android too (`CLOCK_BOOTTIME`); methods fingerprint, face and biometrics; Android wording of Settings' footnotes; icons.
3. **Android:** authentication with androidx `BiometricPrompt`, the lock window, `FLAG_SECURE`, the scene phases, Settings' rows and the Require picker. In files of their own.
4. Emulator checks, ADR 0090, docs, review.

### Decisions
- **The lock is a window of its own (a full-screen dialog of the activity), not a Compose overlay in the root.** SkipUI draws every sheet, full-screen cover (Settings) and alert in a dialog window above the root view, so an overlay there would lie under them. Same reason as ADR 0035.
- **Nothing new can open above it:** the content's recomposition stands still while the lock or the privacy cover is up, so a sheet or alert that becomes due (a picked shared file) is only created after the unlock. The content view is also hidden. Rejected: a second activity (it starts a moment after the content is back on screen, and it would lie over the system's file picker).
- **`FLAG_SECURE` on the activity as long as App lock is on,** not only while locked: the system can take the recents picture before the app hears it was left. Cost: no screenshots of Keep while App lock is on. The lock window itself has no data and stays without the flag.
- **Biometrics of class 2 (weak) or the device credential,** in one prompt: the counterpart of `deviceOwnerAuthentication`, and the only combination Android 9 and 10 offer with a credential.
- **No screen lock on the device:** App lock is unavailable, and turns itself off if the screen lock is removed (ADR 0035). Only `KeyguardManager.isDeviceSecure == false` counts; every other failure keeps the lock.
- Returning from a system picker counts as a return from the background, so with Immediately the app asks again. Rejected: an exception for pickers, because the phone can be left lying there.

### Failure paths
| What fails | What the user sees | Logged / tracked |
|---|---|---|
| Prompt cancelled, timed out, app left | lock screen with Unlock | info |
| Too many attempts, sensor unavailable, other errors | the system's own message or its PIN screen; then the lock screen with Unlock | Logger, `AppLockAuthenticationError` |
| The prompt can't be shown (no activity, activity stopped or destroyed) | lock screen with Unlock; the call always ends | Logger, tracked |
| No biometrics enrolled | the prompt asks for PIN, pattern or password | not an error |
| No screen lock | the switch is disabled with a footnote; a lock that was on turns off | Logger |
| Can't tell whether there is a screen lock | nothing changes; locked stays locked | Logger |
| The lock window can't be shown | an empty screen: the content is hidden first | Logger |
| The clock can't be read | locked | Logger |
| Process killed | locked at the next launch, before the first frame | not an error |

### Tests per AC
| AC | Proof |
|---|---|
| #1 | AppLock's unit tests (iOS and Android), policy tests for unreadable time; emulator: launch, delay not reached, delay reached, PIN and fingerprint, process killed |
| #2 | emulator: recents picture and `screencap` with the lock on; lock over a sheet, an alert, Settings, an incoming file |
| #3 | authenticator result mapping tests; emulator: no biometrics, wrong fingerprints up to the lockout, cancel, no PIN; list in the notes |
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
**What the user sees (AC #3), tried on an API 34 emulator on 2026-12-31**

| Case | What the user sees |
|---|---|
| Launch, also after the process was killed | the lock screen before the first frame, and the prompt over it |
| No biometrics enrolled | the system's screen for the PIN, pattern or password; the button says Unlock with a lock icon |
| Fingerprint enrolled | "Keep", "Unlock Keep to see your expenses.", the sensor icon and Use PIN; the button has a fingerprint icon |
| Wrong finger | the prompt stays |
| Too many wrong fingers (6 tried) | the system changes to its PIN screen |
| Cancel, or Home while the prompt is up | the lock screen with Unlock; no new prompt by itself until the app is left and opened again |
| Back on the lock screen | leaves the app, which stays locked |
| Screen lock removed while App lock is on | App lock turns itself off (logged); its switch is disabled with "To use App lock, set a screen lock in your device's settings." |
| Turning App lock on or off | asks first; a cancel leaves the option |

**What the lock covers (AC #1, #2), same emulator**

- Immediately: locked on return. After 1 minute: 5 s away shows only the privacy cover, 70 s away locks.
- An open Add Transaction sheet (typed amount kept), an open alert with the keyboard, the Settings cover: all under the lock.
- A file picked in the system's picker: its sheet was due while the app was locked and appeared only after the unlock.
- Recents: an empty card. `screencap` is refused.

**Found on the emulator and fixed**

- A sheet copies `FLAG_SECURE` when it opens, so the Settings cover in which App lock was turned on didn't have it until it was reopened. The flag is now set on every open window (Android 10 and later; on Android 9 that one cover gets it when reopened).
- The voice sheet (KEEP-147) stopped the microphone in `onChange(of: scenePhase)`, which waits for the unlock while the lock holds the content still. It now listens for the activity's `onStop` in a task. `dumpsys audio` shows the recording ending as the app is left.
- The lock window had grey and black system bars; the prompt's title scrolled because it has one line.

**Screenshots of the lock screen:** `adb emu screenrecord screenshot <folder>` photographs the emulator's display from the Mac. No switch in the app, so no build is weaker for it.

**Not proven here, needs a real phone:** real fingerprint and face sensors, manufacturers' prompts, the recents gesture, a long time in deep sleep, casting and screen recording. Android 9 and 10, whose PIN screen is an activity of its own, have no emulator image on this Mac: that branch is covered by unit tests only.
<!-- SECTION:NOTES:END -->
