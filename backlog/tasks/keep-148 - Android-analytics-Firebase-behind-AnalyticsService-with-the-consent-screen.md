---
id: KEEP-148
title: 'Android analytics: Firebase behind AnalyticsService, with the consent screen'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-31T09:35:00Z'
labels:
  - android
  - skip
  - analytics
  - privacy
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-146
references:
  - >-
    backlog/tasks/keep-114 -
    Ask-for-analytics-consent-on-first-launch-Share-Not-now-and-add-a-Settings-toggle.md
  - https://skip.dev/docs/modules/skip-firebase/
type: feature
project: android
ordinal: 25000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The same analytics events as iOS (`docs/contracts/` analytics events) are sent from Android, only after consent, through the existing `AnalyticsService` seam.

### Scope
- **SDK:** the Firebase iOS SDK doesn't build for Android. Use SkipFirebase (SkipFirebaseAnalytics) or the Firebase Kotlin SDK behind `AnalyticsService`, registered from Integration. Add a separate Android app in the Firebase project (`google-services.json`, kept out of git if it holds anything secret; decide in the plan).
- **Consent:** the first-launch consent and Settings toggle from KEEP-114 work on Android. Analytics collection is off until the user agrees, exactly as on iOS.
- **Events:** the analytics event contract holds on Android; a platform property tells the two apps apart.
- **Privacy:** the Play Console Data safety form gets the collected data. Write the answers in the notes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Android sends the contract's events through AnalyticsService only after consent; with consent off nothing is sent (checked in Firebase DebugView)
- [ ] #2 The consent screen and Settings toggle from KEEP-114 work on Android
- [ ] #3 The analytics event contract in docs/contracts/ mentions the platform property; the Data safety answers are in the notes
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
**Research (2026-12-31)**
- Firebase BoM 35.3.0. `FirebaseInitProvider` (firebase-common) starts Firebase before any code of ours: removed from the manifest. Analytics reads its app id from the string resource `google_app_id`, so the config goes in as resources and `FirebaseOptions.fromResource` reads the same ones.
- Crashlytics from 21.1.0 uploads **heap dumps** (Android 17+, switched on by Google's servers, no switch in the app). A heap holds amounts and names. 20.0.6 is the last version without that code, so it is pinned.
- `deleteUnsentReports()` only covers reports of earlier launches. Errors recorded in this one stay in files and would be sent after a later Share, so Keep deletes the files too.

**Approach**
1. Move `IntroGuide` to `shared/` (move only), then its Android block. iOS doesn't change.
2. `android/Sources/UsageReporting`: `AndroidAnalyticsService: AnalyticsService` over a `ReportingSDK` protocol. It decides everything about consent and is tested without a JVM. The Kotlin side only carries calls out.
3. App: `FirebaseReporting` (Kotlin SDK), registered in `Composition`; consent applied in `onLaunch`; the intro in place of the tabs while it is pending (recovery first); the About switch.
4. Gradle: SDK, `.dev` suffix for debug, resources from `~/.config/keep/android/firebase/<Release|Debug>/google-services.json` by package name; debug without it warns, release fails naming the path. Manifest: provider, AD_ID and ad services removed, collection and ad signals off.
5. Docs: ADR 0093, contract, README, AGENTS, licenses, privacy policy. After KEEP-151: its flows.

**Failure paths**
| What fails | What the user sees | Log |
|---|---|---|
| No config in the build (debug only) | nothing; Share is stored, nothing is sent | info |
| Firebase can't start | nothing; stays off, tried again at the next launch or Share | error with the reason, not tracked |
| A call into the SDK throws | nothing | error, not tracked (it would loop) |
| Files can't be deleted when switching off | nothing; tried again at the next launch | error |
| Release build without config | the build stops, naming the path | Gradle |
No new error UI: the same as iOS.

**Tests per AC**
- #1: unit tests of `AndroidAnalyticsService` (nothing before Share, start once, off, on again, failed start, no config, screen_view name, only domain, code and metadata of an error); merged manifest of the built APK; emulator with the `.dev` app: logcat, files and network before Share, after Share, after switching off. DebugView: the user, steps in the notes.
- #2: IntroGuide and Analytics tests (iOS and Android); emulator: first launch, both answers, restart, the switch, App lock over the question.
- #3: contract and notes.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Also depends on KEEP-114 (analytics consent). It has no task file in the repo, so it is not listed as a dependency.
<!-- SECTION:NOTES:END -->
