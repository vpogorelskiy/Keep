---
id: KEEP-137
title: Apple-only APIs behind seams in the shared packages
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-22T21:24:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-113
  - KEEP-119
references:
  - >-
    backlog/tasks/keep-119 -
    Integration-module-as-the-composition-root-AppUI-and-features-see-only-Api-packages-storage-wiring-out-of-features.md
  - ios/scripts/check_swift_style.py
  - https://github.com/vpogorelskiy/Keep/pull/16
type: chore
project: ios
ordinal: 15000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2. **Base branch:** `main`.

### Goal
Every package that will build for Android uses only Foundation and Swift APIs that exist there. The Apple-only parts sit behind small protocols, and Integration (KEEP-119) picks the implementation for each platform.

### Known hits (from the KEEP-113 research and the KEEP-119 review)
| API | Replacement |
|---|---|
| `OSAllocatedUnfairLock` | `Mutex` wrapper on NSLock (Synchronization's `Mutex` needs iOS 18) |
| `os.Logger` | logging facade in CoreUtilities (os.Logger on iOS, SkipFuse OSLog or android.util.Log on Android) |
| CryptoKit SHA-1 | swift-crypto (`Crypto` module); the sync-document contract's test vectors guard it |
| NaturalLanguage lemmas (voice parser) | protocol with a plain-tokenizer fallback |
| NWPathMonitor | `ConnectivityService` protocol |
| UIKit and UserNotifications in `Recurring/Domain` (`RecurringOccurrencesService`, `RecurringReminderScheduler`) | scheduler protocol in RecurringApi; the iOS implementation leaves Domain |

### Scope
1. Find every remaining hit: a script that greps shared packages for imports outside an allow-list.
2. Add the seams and their iOS implementations, registered from Integration.
3. Extend the lint check from KEEP-119 (step 4): shared packages fail lint on an Apple-only import (UIKit, CryptoKit, NaturalLanguage, Network, os, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation, Combine after KEEP-136).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Core, StorageApi, SQLiteStore, the sync-document core, every *Api package and every feature's Domain folder import no Apple-only framework, except TipKit in HelpApi's tips (moved to KEEP-193, agreed with the user)
- [x] #2 Each removed API has a protocol with an iOS implementation registered from Integration, and unit tests use fakes for them
- [x] #3 fastlane lint fails on an Apple-only import in a shared package and passes on the codebase
- [x] #4 No behavior change: fastlane build, build_ui_tests and the touched packages' unit tests are green; test_all and the UI suites run in the user's nightly build on the skip branch after the merge (user's decision, no Xcode Cloud quota)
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
## Findings (the task's table vs. the code, 2026-12-22)
- `OSAllocatedUnfairLock`: no hit left, every lock is already an `NSLock`. Nothing to do.
- `NWPathMonitor`: `NetworkReachability` is in Integration (allowed) and SharedAccess sees only `isOnlinePublisher` through its Deps. It gets a named `ConnectivityService` protocol anyway (decision 5).
- NaturalLanguage is in `Icons/Domain/Search/IconText.swift` (icon-name lemmas), not in the voice parser. VoiceInput's own Apple imports (Speech, AVFoundation) sit in `Speech/`, `Siri/` and `Presentation/`, not in Domain or an Api package, so they are outside AC 1 (KEEP-147 owns Android voice).
- Real hits in AC 1's scope, besides Combine: CryptoKit (CoreDomain `MerchantKey` SHA-256 and `OccurrenceID` SHA-1; SQLiteStore `LocalStoreDiagnostics`, which is dev-only, inside `#if ALLOW_IAP_BYPASS`), `os`/`os.log` (CoreUtilities `Logger`, StorageApi `Bundle+BuildSetting`), UIKit (CoreUtilities `UIApplicationBackgroundTasks`), UserNotifications (CoreUtilities `AppBadgeSetting`, Recurring/Domain `RecurringReminderNotificationCenter`, WalletPayments/Domain `WalletPaymentNotifier`), NaturalLanguage (Icons).
- Already half-seamed: `AppBadgeSetting`, `BackgroundTaskExtending`, `RecurringReminderNotificationCentering` and `NotificationPosting` are protocols; only the Apple implementation sits in the shared package. The work is mostly moving it to Integration.
- Combine: banned by the task only "after KEEP-136" (To Do). The lint keeps it on a separate, off-by-default list, so it is enabled by deleting one line there.
- KEEP-119 has no task file in `backlog/` and no commits. "The lint check from KEEP-119" is taken to be `ios/scripts/check_module_graph.py` (ADR 0073 rules); the new check goes there.

## Design rule (agreed with the user, 2026-12-22)
- A platform capability that differs per platform → a small protocol in a shared package, written in the app's terms (not the shape of the iOS API), an iOS implementation in Integration, a fake in tests, reached through Deps. Android gets its own implementation in its own composition root (KEEP-140). Protocols may change when KEEP-147/150/154 meet the Android side.
- A contract-critical computation (ids in the synced file) → one shared pure-Swift implementation, no protocol, so platforms cannot drift.
- Ubiquitous or singleton collaborators (`Logger.shared`, `IconSuggester.shared`) → a backend set once at launch, not Deps. Tests use non-shared instances and never swap the shared one (unit test classes run in parallel).

## Decisions
1. **Hashing: no swift-crypto, no CryptoKit.** A small pure-Swift `SHA1` and `SHA256` in CoreDomain (it has no dependencies; SQLiteStore already imports it), used by `OccurrenceID`, `MerchantKey` and `LocalStoreDiagnostics`. Guarded by the sync-document contract's test vectors and, in CoreDomain's tests only (not linted), a cross-check against CryptoKit on edge sizes (0, 55, 56, 63, 64, 65 bytes, multi-block) and random inputs. Rejected: swift-crypto (new external dependency, unverified under Skip), a hashing protocol (two code paths for contract-critical ids).
2. **Scope of "shared"** (lint and AC 1): Core except CoreUI, StorageApi, AutomergeStoreApi, SQLiteStore, AutomergeStore, every `*Api` package, every `Sources/**/Domain/` folder. Excluded: CoreUI and AppUI (UI layer), AppleFileStorage (Apple by design), the AppLock, AppReview and Monetization services, DevTools, feature Presentation/Speech/Siri folders. (Awaiting the user's explicit OK.)
3. **Logger**: `Logger.shared` keeps its API (127 files call it). Its output goes to a `LogBackend` protocol in CoreUtilities. Default backend: `print` to stderr. Integration installs `OSLogBackend` (os.Logger, same subsystem and `%{public}` format as today) as the first thing at launch, once. Messages logged before that go to the default backend. StorageApi's `Bundle+BuildSetting` uses the facade. Rejected: `#if canImport(os)` in CoreUtilities (needs a lint carve-out and leaves Apple code in the shared file).
4. **Icons lemmas**: `WordLemmatizing` protocol in Icons; default returns no lemmas (today's result for a language without NL lemma support); `NLWordLemmatizer` in Integration, installed once at launch. Rejected: dropping lemmas (worse iOS suggestions).
5. **ConnectivityService**: protocol in CoreUtilities exposing `isOnline` as an `AsyncStream<Bool>` (emits the current value on subscription, then changes; initial value true while unknown, as today). `NetworkReachability` (Integration) conforms. SharedAccess's Deps still hands the view model a Combine publisher until KEEP-136, so Integration bridges the stream to a publisher in that one place; KEEP-136 deletes the bridge. A fake in tests. Rejected: leaving the bare Deps property (no named seam for Android or for a second consumer such as the Google Drive provider, KEEP-154), a Combine-typed protocol (would add a Combine import to a new shared file).

## Phases (each: build, tests of touched packages and their importers, commit)
1. **Lint first.** `check_module_graph.py`: `APPLE_ONLY_MODULES` (UIKit, CryptoKit, NaturalLanguage, Network, os, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation, plus `os.log` submodule imports) for the scope in decision 2, Combine on a separate list that is not enforced yet. Tests in `scripts/tests/test_check_module_graph.py`. Run it to get the hit list (scope item 1) and write it into the notes.
2. **Hashing.** `SHA1`/`SHA256` in CoreDomain with the contract vectors and the CryptoKit cross-check test; swap `OccurrenceID`, `MerchantKey`, `LocalStoreDiagnostics`. The existing tests stay green unchanged.
3. **Logger.** `LogBackend`, default backend, `OSLogBackend` in Integration, installed at launch (app entry, before any other work); `Bundle+BuildSetting` onto the facade.
4. **Notifications, background time, connectivity.** Move `UserNotificationBadgeSetter` and `UIApplicationBackgroundTasks` (and their registrations from `Container+CoreUtilities`) to Integration; move `UserNotificationReminderCenter` out of Recurring/Domain to Integration, with the protocol and `RecurringReminderRequest` into RecurringApi; the same for WalletPayments' `UNUserNotificationCenter` poster (`NotificationPosting` stays in Domain, the implementation moves). `SilentBadgeSetter` stays (no Apple import). Add `ConnectivityService` (decision 5).
5. **Icons lemmas** (decision 4).
6. **Lint on, docs.** Remove temporary exemptions so the lint passes on the codebase; ADR 0081 (Apple-API seams, the design rule, the allow-list, rejected alternatives); update `doc/ARCHITECTURE.md` (module graph section) and the READMEs of changed packages (Integration, Recurring, StorageApi).

## Failure paths
- Backend not installed: logs go to the default `print` backend, nothing is lost or crashes. A unit test pins that.
- Hashing: pure and total, no failure path. Wrong block-boundary handling is the risk; the edge-size cross-check and the contract vectors cover it.
- Connectivity unknown or monitor not started: `isOnline` starts true, as today, so no false offline banner. Cancelling the stream's consumer must stop observing (a test with a fake).
- Notification add/remove/badge errors: unchanged; the protocols keep their `throws` and the callers keep their handling and `Logger` lines. The move changes no call site's error handling.
- `NLTagger` has no lemmas for a language: the default lemmatizer's empty result is the same fallback as today.
- Lint false positive in a comment or string: the check reads import lines only (the same parser as today's module check).
- No new user-facing error UI; no new analytics.

## Tests per AC
- **AC 1** (no Apple-only import in scope): `check_module_graph.py` on the codebase exits 0; `test_check_module_graph.py` cases for each scope and the Combine exemption.
- **AC 2** (protocol + iOS implementation registered from Integration, fakes in unit tests): `LogBackend` fake test in CoreUtilities (the facade forwards level and text; the mirror file is still written); `WordLemmatizing` fake in IconsTests (the suggester uses injected lemmas; the default gives none; the existing lemma tests move to the NL implementation's tests in Integration); `ConnectivityService` fake in SharedAccess tests and the Integration bridge test; Recurring scheduler and WalletPayments notifier tests keep their fakes against the moved protocols; badge and background-task tests use fakes. Integration test that the container resolves the iOS implementations. Hashing is shared code, not a seam: contract vectors plus the CryptoKit cross-check instead.
- **AC 3**: lint test cases (fails on `import UIKit` in a Domain folder and in an `*Api` package, passes on the same import in a feature's Presentation folder and in AppUI); `fastlane lint` on the branch.
- **AC 4**: `fastlane build`, `test_package` for every touched package and importer (CoreDomain, CoreUtilities, Icons, StorageApi, SQLiteStore, Recurring, RecurringApi, WalletPayments, Transactions, SharedAccess, Integration), `test_all` once at the end (CoreDomain and CoreUtilities are used everywhere), `cloud_tests`. No screen changes, so no screenshots.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Phase 1 (lint) done 2026-12-22. `ios/scripts/check_module_graph.py` check 5: `APPLE_ONLY_MODULES` (UIKit, CryptoKit, NaturalLanguage, Network, os, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation; `import os.log` counts as `os`) in shared code. Shared = Sources/ of StorageApi, AutomergeStoreApi, SQLiteStore, AutomergeStore, every `*Api` package, Core except CoreUI and except `Presentation/` folders inside Core, and every `Domain/` folder of a feature. Combine sits in `PENDING_APPLE_ONLY_MODULES` (not enforced until KEEP-136). A UIKit import in a Domain folder is reported once, by the older Domain rule.
Deviation from the plan: Core's `Presentation/` folders count as UI (the only hit is `Icons/Presentation/CatalogOrSystemIcon.swift`, a SwiftUI view), like feature Presentation folders.
Deviation from the plan: a `BASELINE` of the 10 hits below keeps `fastlane lint` green during the phases. A new hit fails at once, and so does a baseline entry whose hit is gone, so each phase deletes its lines; it is empty at the end (phase 6).
Hit list (scope item 1), all as predicted in the plan:
- CryptoKit: CoreDomain `MerchantKey`, `OccurrenceID`; SQLiteStore `LocalStoreDiagnostics` (phase 2)
- os: CoreUtilities `Logger`; StorageApi `Bundle+BuildSetting` (phase 3)
- UIKit: CoreUtilities `UIApplicationBackgroundTasks`; UserNotifications: CoreUtilities `AppBadgeSetting`, Recurring/Domain `RecurringReminderNotificationCenter`, WalletPayments/Domain `WalletPaymentNotifier` (phase 4)
- NaturalLanguage: Icons `IconText` (phase 5)
Verified: `python3 -I -m unittest discover -s scripts/tests -t scripts/tests` (95 tests, incl. 10 new and a run on the real codebase) and `fastlane lint` pass. No Swift changed, so no app build or package tests this phase.

Phase 2 (hashing) done: `SHA1Hasher`, `SHA256Hasher`, `HexEncoding` in CoreDomain/Hashing (FIPS 180-4 names kept, so a swiftlint identifier_name block is disabled around the two compress functions). `OccurrenceID`, `MerchantKey` and `LocalStoreDiagnostics` use them; `MerchantKey` no longer needs Foundation's `String(format:)`. HashingTests: NIST vectors (empty, abc, two-block, a million a), chunked updates, finalize reuse, and CryptoKit cross-checks on 0...300 bytes and 200 seeded random inputs (`#if canImport(CryptoKit)`). The contract vectors in MerchantKeyTests and OccurrenceIDTests pass unchanged. build + test_package CoreDomain, SQLiteStore, Recurring, WalletPayments: 782 passed, 0 failed. 3 BASELINE entries removed.

Phase 3 (logging) done: `LogLevel`, `LogBackend`, `StandardErrorLogBackend` in CoreUtilities; `Logger.shared` keeps its API, takes its backend from `use(_:)` and writes to standard error until then. `OSLogBackend` (same `%{public}@` os_log, same subsystem rule) and `PlatformBackends.install()` in Integration; installed first in `KeepApp.init` and at the top of every `IntentEntryPoints` method, because an App Intent can start the process on its own path. StorageApi's `Bundle+BuildSetting` logs through the facade (StorageApi now depends on CoreUtilities; allowed for an Api package). The old subsystem tests moved to `OSLogBackendTests`. New `LoggerBackendTests` use their own `Logger` instances, never the shared one. CoreUtilities, StorageApi and Integration tests: 121 passed. 2 BASELINE entries removed. CoreUI's `UITestLaunchConfigurator` still uses `os` (CoreUI is out of scope).

Phase 4 (notifications, background time, connectivity) done. Deviation from the plan: `NotificationPosting` took a `UNNotificationRequest`, so WalletPayments' Domain got a neutral `PaymentNotificationRequest` (identifier, title, body, thread, draftId); `UserNotificationWalletPaymentNotifier` is now `WalletPaymentNotifier` (no UN import), and `UserNotificationPaymentPoster` in Integration builds the `UNNotificationRequest`. `RecurringReminderRequest` and `RecurringReminderNotificationCentering` moved to RecurringApi; `UserNotificationReminderCenter`, `UserNotificationBadgeSetter` and `UIApplicationBackgroundTasks` are in `Integration/Platform/` (the `backgroundTaskExtender` key moved there too, as it is only used by Integration). `ConnectivityService.onlineUpdates() -> AsyncStream<Bool>` is in CoreUtilities; `NetworkReachability` conforms; `onlinePublisher()` (Integration) bridges the stream to the Combine publisher SharedAccess reads, replaying the latest value and stopping the stream when the publisher is released (`TODO(KEEP-136)` marks it for deletion). The `networkReachability` container key became `connectivityService`. New tests: `UserNotificationAdaptersTests` (content mapping; the center needs an app host), `ConnectivityPublisherTests` (initial true, follows the stream, drops repeats, cancel and release end the stream), WalletPaymentNotifierTests on the neutral request. build + test_package CoreUtilities, Recurring, WalletPayments, Integration, SharedAccess, Transactions, VoiceInput: 1046 passed, 0 failed. 4 BASELINE entries removed; only Icons is left.

Phase 5 (icon lemmas) done: `WordLemmatizing` (public, in Icons) takes the text and a language code and returns raw word → base form; `IconSuggester` normalizes both and ignores a lemma equal to its word, as before. `IconSuggester.shared.use(_:)` installs the lemmatizer once (lock-protected, like `Logger`); the default knows no words. `NLWordLemmatizer` (NLTagger) is in `Integration/Platform/` and installed by `PlatformBackends.install()`; Integration now depends on Icons. `IconText.lemmas` and the NaturalLanguage import are gone. Finding: `testDefaultNamesSuggestTheirDefaultIcon` (hit rate ≥ 0.93 over every default name in every language) passes without any lemmatizer, so lemmas are a refinement, not something the defaults depend on. New tests: FakeLemmatizer cases in IconSuggesterTests (a word only the lemma can match, language code without region, normalization, `use`), NLWordLemmatizerTests in Integration (the old IconSearchTests lemma tests moved there). Icons, Categories, Integration, IconPicker, Accounts tests pass. One unrelated flake seen once under load: `AddCategoryViewModelTests.testSaveCreatesNewCategory` saves and then sleeps a fixed 0.2 s before asserting; it passed on the rerun. Not changed here. BASELINE is empty.

Phase 6 (lint on, docs) done: the BASELINE mechanism is deleted (it was empty); `CodebaseTests.test_the_codebase_is_clean` runs the check on the real tree. ADR 0081 (seams table, the three kinds of fix, scope, rejected alternatives), its README index line, ARCHITECTURE (module graph and seams), Integration README (Platform/, PlatformBackends) and Recurring README updated; the `no_print` lint message names `Logger.shared`. Left alone on purpose: CoreUI `UITestLaunchConfigurator` (`os`, CoreUI is not shared), DevTools `StoreContentChecksum` (CryptoKit, DevTools is Integration-only), VoiceInput Speech/Siri folders (KEEP-147).

Review fixes (commits 96dd094b and the one after): the wiring of PlatformBackends (wire(logger:suggester:), idempotence, every IntentEntryPoints method installs), Logger's default backend, Container keys for connectivityService and backgroundTaskExtender, the UNNotificationRequest each adapter builds (identifier, calendar trigger, nil trigger), a lock-protected recorder in ConnectivityPublisherTests, literal SHA digests at the padding boundaries; the bridge emits nothing until the stream's first value; PaymentNotificationRequest lost its redundant identifier (draftId is the request id); doc and README corrections (Integration README path, Icons README, ConnectivityService contract, KEEP-id in script comments, lint message); OSLog added to APPLE_ONLY_MODULES. Accepted risks, not changed: NetworkReachability itself is untested (needs a path-source protocol around NWPathMonitor; the stream contract is covered through the fake), assertionFailure on a second Logger.use(_:) and a LogBackend.write that passes file/line/function parts are left until Android shows what the protocol needs, extra lint tests for comments/strings containing an import. Known gaps recorded in ADR 0081: TipKit (HelpApi/Presentation/Tips) and UniformTypeIdentifiers (StorageApi/AutomergeDocumentFileNaming.swift) are Apple-only frameworks inside shared packages that the task's list did not name; they need their own decision (widen or follow-up task). 
Review full 2026-12-22: 0 Critical, 12 Important (6 comments, 6 test-gap), 10 Advisory; added: none (needs judgment: doc accuracy and test coverage of wiring)

Changed after review discussion with the user: IconSuggester takes its WordLemmatizing in init only (shared, use(_:) and the lock deleted); Integration's iconSuggester key (singleton, NLWordLemmatizer) is passed to IconPickerViewsFactoryImpl(suggester:), whose registration moved from IconPicker to Integration's DI/Container+IconPicker.swift (IconPicker no longer depends on Factory). With only the logger left, PlatformBackends became OSLogBackend.install() (once-only), called from KeepApp.init and every IntentEntryPoints method. ADR 0081, ARCHITECTURE.md and the Integration and Icons READMEs updated; rejected alternatives recorded. Checked: lint, build, test_package Icons, IconPicker, Integration, CoreUtilities, AppUI, Categories, Accounts.

Scope (user's decision, 2026-12-22): UniformTypeIdentifiers left StorageApi in this task (StorageApi keeps AutomergeDocumentFileNaming.typeIdentifier(in:) as a String; CoreUI's UTType.document(identifier:fileExtension:) builds the picker type for AppUI's DocumentRecoveryScreen and SharedAccessScreen; UniformTypeIdentifiers added to APPLE_ONLY_MODULES). TipKit in HelpApi's tips moved to the follow-up KEEP-193 (m-8), so AC #1 names it as the one exception. Cloud tests have no quota: the DoD's cloud run is replaced by its local fallback, cloud_tests local:true.

UniformTypeIdentifiers move checked: lint, build, test_package StorageApi, CoreUI, AppUI, SharedAccess (183 passed, 0 failed; KeepTests builds, its AppIdentifiersTests runs in test_all). Not run here, by the user's decision: test_all and the UI suites. The user runs the full unit and UI suites at night; AC #4 and DoD #1 wait for that run, and the PR stays a draft until then.

Checked on 2026-12-22: AC #1 (module-graph lint clean; TipKit in HelpApi's tips is the agreed exception, KEEP-193), AC #2 (each seam has an Integration implementation and fakes in the unit tests), AC #3 (check_module_graph.py and its tests pass), DoD #1 (build and the touched packages' unit tests), DoD #3 (lint), DoD #4 (ADR 0081, ARCHITECTURE.md, Integration, Icons and Recurring READMEs). Still open: AC #4 and DoD #2. test_all and the UI suites haven't run since phase 6, and build_ui_tests hasn't run since IconPickerSheet, SharedAccessScreen and DocumentRecoveryScreen changed (non-visual changes). The user runs the nightly build on the skip branch after this PR is merged.

build_ui_tests passed on 2026-12-22. AC #4 reworded by the user's decision: test_all and the UI suites run in the nightly build on the skip branch after the merge, since Xcode Cloud has no quota. DoD #2 checked on the same terms: the screen changes (IconPickerSheet takes its suggester, SharedAccessScreen and DocumentRecoveryScreen build the picker type through CoreUI) change nothing visible, so no screenshots; the UI tests compile; the affected suites run in that nightly build.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
What changed: the shared packages (Core except CoreUI, StorageApi, AutomergeStoreApi, SQLiteStore, AutomergeStore, every *Api package, every feature Domain/ folder) no longer import Apple-only frameworks, so they can build for Android under Skip. ios/scripts/check_module_graph.py rejects UIKit, CryptoKit, NaturalLanguage, Network, os, OSLog, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation and UniformTypeIdentifiers in shared code (Combine follows once the view models drop it). Decision and rejected alternatives: ADR 0081.

How:
- Hashing: shared pure-Swift SHA-1 and SHA-256 in CoreDomain (no protocol, so the synced ids of OccurrenceID and MerchantKey can't drift between platforms), pinned by NIST vectors, hashlib vectors at the padding boundaries and an iOS-only CryptoKit cross-check.
- Logging: Logger sends its lines to a LogBackend (standard error by default); OSLogBackend.install() makes the unified log the backend, first in KeepApp.init and in every IntentEntryPoints method.
- Per-platform capabilities as protocols in shared packages with iOS implementations in Integration: ConnectivityService (NetworkReachability, with a Combine bridge until the view models move to AsyncStream), AppBadgeSetting, BackgroundTaskExtending, RecurringReminderNotificationCentering, NotificationPosting, WordLemmatizing (NLWordLemmatizer).
- IconSuggester takes its lemmatizer in init; Integration's iconSuggester key feeds the icon picker's views factory, whose registration moved to Integration.
- UniformTypeIdentifiers: StorageApi keeps the document type identifier as a string; CoreUI's UTType.document(identifier:fileExtension:) builds the pickers' type.

Verified: fastlane build, build_ui_tests and lint; the script tests; the touched packages' unit tests after every change; test_all at phase 6 (2906 passed). /ios-review-pr (full): 0 Critical, 12 Important, all fixed or recorded. Not run here, by the user's decision: test_all and the UI suites after the last changes; they run in the nightly build on the skip branch after the merge (no Xcode Cloud quota).

Follow-ups: KEEP-193 (TipKit out of HelpApi, m-8); KEEP-136 adds Combine to the lint's list; NetworkReachability itself has no unit test (needs a path-source protocol).
<!-- SECTION:FINAL_SUMMARY:END -->
