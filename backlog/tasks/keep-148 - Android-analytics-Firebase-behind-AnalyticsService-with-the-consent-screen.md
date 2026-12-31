---
id: KEEP-148
title: 'Android analytics: Firebase behind AnalyticsService, with the consent screen'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-31T14:07:00Z'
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
  - https://github.com/vpogorelskiy/Keep/pull/43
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
- [x] #2 The consent screen and Settings toggle from KEEP-114 work on Android
- [x] #3 The analytics event contract in docs/contracts/ mentions the platform property; the Data safety answers are in the notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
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

### Decisions (ADR 0093)
- **Firebase's Kotlin SDK, not SkipFirebase.** Size: 1.0 MB of bytecode in the 216 MB release APK (all of `com.google`). SkipFirebase's size is an estimate, not a build: the same libraries plus its bridge. Same Google libraries underneath; SkipFirebase pins its own BoM, pulls the Firebase iOS SDK into the Android graph and sends an error's description.
- **Crashlytics held at 20.0.6** (Analytics 24.0.0): from 21.1.0 it can upload a heap dump on Android 17+, controlled by Google's servers with no switch in the app. Rejected: the current version with the console switch off.
- **No reports of native (Swift) crashes** (`firebase-crashlytics-ndk`): minidumps hold stack memory, where amounts and names can be. They are in Play Console's Android vitals. Rejected: adding it to match iOS.
- **Crash reports carry no exception messages**; logcat keeps the original.
- **`ViewActionAnalyticsMapper` moved from AppUI to `shared/Services/ActionAnalytics`**, so the tap events have one definition. Android's shell now also sends `home` and `sheet_dismissed`, which it never did. Rejected: a copy in `android/`.
- **Bug found:** `trackScreen` did nothing on Android. Its file was inside `#if canImport(SwiftUI)`, and Skip generates no bridge for code in there. The guard is gone.
- **Known gap, accepted:** from Share until the app first returns from the background, the SDK drops `screen_view` (it starts after the activity and thinks the app is in the background). Other events are sent. Rejected: restarting the activity (visible) and an invisible helper activity.
- **No `platform` parameter:** Analytics has the dimension Platform, from the data stream.
- The question replaces the tabs instead of covering them; the config becomes string resources without the google-services plugin.

### Checked on the emulator (`.dev` app, verbose SDK logs, packets of the app's UID)
| State | Result |
|---|---|
| First launch, no answer | only the exchange-rate host; 0 Firebase files; 0 Google SDK log lines |
| Share | Firebase starts only now; contract events logged with `origin=app` (`screen_view`, `sheet_dismissed`, `favorite_add_tapped`, `document_opened`), "Successful upload" 204 |
| Not now | nothing sent, 0 files |
| Switch off (Settings › About) | collection off, ID reset, upload queue and jobs empty; then 0 bytes sent while the app was used |
| Offline crash and recorded error, then off, then online and relaunched | event files 1 → 0, queue 2 → 0, 0 bytes sent, 0 Firebase files |
| Recorded error | `StorageApi.DocumentOpenError 1`, `layer`, `operation`, nothing else |
| Crash | type and stack without the message; logcat has the original |
| Relaunch while sharing | collection on from the first screen |
| App lock | covers the question at launch and the switch after a return |
| Debug build without the config | one warning, runs, Share sends nothing |
| Release code with R8 (temporary build with the `.dev` id) | same results: silent before Share, events after, off works |
| Release build without the config | fails and names the path |
| Debug APK's merged manifest | no `AD_ID`, no ad services, no `FirebaseInitProvider`, no install referrer |

### Open part of AC #1: DebugView, for the user
1. Install the debug app: `android/scripts/run.sh`.
2. `adb shell setprop debug.firebase.analytics.app com.vpogorelskiy.keep.dev`
3. Firebase console › the project of the iOS apps › Analytics › DebugView; pick the app `com.vpogorelskiy.keep.dev` and the device.
4. First launch: DebugView stays empty while the question shows. Tap **Share**.
5. Go to the home screen and back to Keep (see the known gap), then open Settings and Add. `screen_view`, `sheet_dismissed` appear within seconds.
6. Settings › About › Share usage statistics **off**; use the app: nothing new appears.
7. `adb shell setprop debug.firebase.analytics.app .none.`
8. Crashlytics (optional): sharing on, `adb shell am crash com.vpogorelskiy.keep.dev`, open the app again; the crash is listed without a message.

### Privacy policy
Android sends the same kinds of data as iOS, so only the sentence that named the iOS version changed, to "iOS or Android", in all 21 languages.

### Licences
Added "Firebase Android SDK" (Apache 2.0) to Android's list. The Analytics library is under Google's Android SDK licence, not open source, so it isn't listed.

### Follow-ups
- KEEP-152: Crashlytics Gradle plugin, mapping file (and native symbols for Play); then drop `res/values/crashlytics.xml`.
- iOS: `deleteUnsentReports` has the same limit there (errors of the running session stay on disk after switching off). Not checked on iOS, not changed here.
- Both apps show the same name and icon on the launcher.

**Play Console › Data safety, the answers** (from Firebase's and Analytics' disclosure pages, read 2026-12-31; the user checks and submits them)
- Does the app collect or share user data: **yes**. All of it encrypted in transit: **yes** (HTTPS/TLS). Can users ask for deletion: **yes**, the switch resets the ID and deletes what wasn't sent; what was sent expires (2 months, crash reports 90 days), and the policy names an email address. No account, so no account deletion.
- **Shared: no** for every type. Google processes it for Keep (a service provider), Google Signals, Ads links and data sharing settings stay off.
- Every type below: collected, **optional** (only after Share), not processed ephemerally, purpose **Analytics** (crash types: Analytics; "App functionality" isn't ticked, because nothing in the app depends on it).
| Play's type | Collected | What it is |
|---|---|---|
| App activity › App interactions | yes | screens and the contract's events |
| App info and performance › Crash logs | yes | Kotlin crashes and app freezes: exception types and stack traces, no messages |
| App info and performance › Diagnostics | yes | recorded errors (domain, code, our metadata), device model, versions |
| Device or other IDs | yes | the random app-instance ID, installation ID and Crashlytics ID. No advertising ID, no Android ID |
| Location › Approximate location | yes | city level, worked out by Google from the IP address; the app reads no location |
| Financial info (amounts, purchases), Contacts, Files, Messages, Photos, Audio, Personal info | no | amounts and names never leave the device; nothing is sold on Android |
- Audio: voice input goes to the phone's own speech service on the user's command, not to Keep's developer: not declared as collected. The exchange-rate request holds only a currency code.
- Advertising ID declaration (App content): **no**, the app doesn't use it.

Review full 2026-12-31: 0 Critical, 11 Important (4 comments, 3 project-rule, 2 test-gap, 1 silent-failure, 1 privacy), 13 Advisory; added: UsageReporting in the lint, raw-color and style checks; ActionAnalytics and the Android app in the paths of analytics.md
All Important ones are fixed. One is fixed by a comment only: the crash filter in Kotlin has an `if (isReporting)`, but Swift passes the value and its tests cover it, so Kotlin decides nothing.
Privacy policy, second change: Google Play can show crash reports of the app when the user shares diagnostics with Google; now stated in all 21 languages, next to the sentence on Apple's.

Changed after the review (failure path "Files can't be deleted when switching off"): sharing now also stays off after a new Share until the deletion has worked, so old data is never sent with a new consent. The app tries again at the next launch and at the next Share.

### Checks on the last code commit (b68378510)
- iOS: `fastlane build`, `lint` pass; `test_all` 3201 passed, 0 failed, 5 skipped; `build_ui_tests` compiles.
- Android: `build.sh` passes; `android` 164, Core/Analytics 38, IntroGuide 9, ActionAnalytics 18 tests, 0 failures.
- Emulator, repeated after the review fixes: offline crash and error, switched off, back online, relaunched: event files 1 → 0, queue 2 → 0, no data sent, 0 Firebase files.
- The iOS UI suites were not run: left to the nightly, on the user's instruction.

### Definition of Done #2, open
The question and the switch are KEEP-114's screens, unchanged. The question was looked at in light and dark on the emulator, About only in dark. The comparison with Penpot was **not done**: no Penpot session was connected.

### Left for after KEEP-151
PR #42 was still open. Once it is in `skip`: use `com.vpogorelskiy.keep.dev` in `android/scripts/e2e.sh` and the flows, answer the consent question (`analyticsConsent.notNow`) in the launch subflow, wait about 3 s after `pm clear` before starting the app (Android can kill the new process otherwise), and run the flows. Whichever PR merges second does this.

Blank start seen once on the emulator (light.png, 11:13): not a bug in Keep. Android killed the new process ("remove task") because the app was started right after `pm clear`; with about 3 seconds in between it did not happen again.

### On top of KEEP-151 (merged into `skip` as c566a7611)
- `android/e2e` and `e2e.sh` use `com.vpogorelskiy.keep.dev`. `subflows/launch.yaml` answers the consent question with "Not now"; the new `relaunch.yaml` is for starts after a restart and fails if the question comes back. Rejected: one subflow that answers the question only when it shows, because it would hide a question that returns.
- `first-launch` checks that the question shows, that no tab bar, add button, settings button or Home content is behind it, and that it does not come back after a restart.
- Local result on a quiet Mac, emulator API 34, debug build with the Firebase config: 21 of 21 passed (7 flows, 3 rounds), no failure and no "Keep isn't responding"; 0 Firebase files afterwards. This replaces the section "Left for after KEEP-151".

### Checks on the last code commit (d5cc01775), after the merge
- iOS: `fastlane build` and `lint` pass; `test_all` 3201 passed, 0 failed, 5 skipped; `build_ui_tests` compiles. UI suites left to the nightly, on the user's instruction.
- Android: `build.sh` passes; `android` 165 run, 0 failed (1 skipped: the fixture recorder); Core/Analytics, IntroGuide and ActionAnalytics pass.
- GitHub: "Android" passes. "Android end-to-end" passes on its second attempt (7 of 7 flows); in the first one GitHub had no Mac runner for the APK job, so nothing ran.
<!-- SECTION:NOTES:END -->

## Comments

<!-- COMMENTS:BEGIN -->
author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, state): `AndroidAnalyticsService` keeps `collecting`, `isStarted` and `hasLeftovers` as separate flags; one enum would rule out impossible combinations.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, concurrency): `track` and `recordError` check the flag and call the SDK outside the lock, so an event from another thread can land just after switching off. The next launch without consent deletes it.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, privacy): `ErrorReport` could take an `Error` and go through `ReportableError` itself, so its type guarantees that only domain and code are in it.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, state): `ReportingSDK.start()` could return a handle with the calls that need a started SDK, so the compiler checks the order.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, state): `PresentedTransactionForm` pairs form and analytics screen by hand; static factories, as in `PresentedFavoriteForm`, would do it in one place.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, other): `trackSheetDismissal` is at the call site for some sheets and inside the sheet for others; pick one.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, test-gap): no test reaches the `analyticsConsentController().start()` call in `KeepAppDelegate.onLaunch`, because the app module has no test target. Checked on the emulator only.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, test-gap): nothing checks the manifest automatically (removed start-up provider and ad permissions, collection off by default). A small check of the merged manifest in CI would.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, test-gap): `.github/workflows/android.yml` does not run the tests of Core/Analytics, Features/IntroGuide and Services/ActionAnalytics on Android.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, silent-failure): a malformed google-services.json fails the Gradle build with a bare cast error; naming the file would help. A broken Release file also stops debug builds.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, other): no app passes `usageStatistics: nil` to `AboutViewsFactoryImpl` any more; the optional and its branches can go.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, project-rule): `KeepRootView` resolves `Container.shared.analyticsService()` in a view, as iOS `AppRootView` does, although `analytics.md` forbids it in views; the rule should name the root view as the exception.

---

author: @claude
created: 2026-12-31T11:08:00Z

---

Advisory (review, privacy; there before this task): the privacy policy still introduces the app as one for iPhone and speaks of iCloud, Apple backups and the iPhone settings only. It needs an Android pass in all languages before the first public Android release (KEEP-152).

---
<!-- COMMENTS:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Android sends the same analytics events as iOS, plus crash reports, and only after **Share**. Firebase doesn't start before that; switching off stops it, resets the ID and deletes what wasn't sent.

- **Code:** `UsageReporting` holds all consent decisions, with unit tests; a thin Kotlin file calls Firebase. The question and the Settings switch are the shared screens. `ActionAnalytics` gives both apps one definition of the tap events. `trackScreen` did nothing on Android and now works.
- **Build:** the debug app is `com.vpogorelskiy.keep.dev`. The Firebase config stays outside the repo; a release build without it fails. No advertising ID or ad services.
- **Decisions (ADR 0093):** Firebase's Kotlin SDK; Crashlytics held at 20.0.6 because newer versions can upload heap dumps; no native crash reports and no exception messages; no `platform` parameter, Analytics has that dimension.
- **Known gap:** from Share until the app first returns from the background, `screen_view` isn't sent.
- **End-to-end tests:** KEEP-151's flows use the debug id and answer the question with "Not now"; `first-launch` checks the question itself.
- **Open:** the DebugView check of AC #1 (steps in the notes) and the Penpot comparison.
<!-- SECTION:FINAL_SUMMARY:END -->
