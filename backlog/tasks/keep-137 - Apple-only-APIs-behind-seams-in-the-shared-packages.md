---
id: KEEP-137
title: Apple-only APIs behind seams in the shared packages
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-22T07:43:00Z'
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
- [ ] #1 Core, StorageApi, SQLiteStore, the sync-document core, every *Api package and every feature's Domain folder import no Apple-only framework
- [ ] #2 Each removed API has a protocol with an iOS implementation registered from Integration, and unit tests use fakes for them
- [ ] #3 fastlane lint fails on an Apple-only import in a shared package and passes on the codebase
- [ ] #4 No behavior change: fastlane build, test_all and the UI suites are green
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
## Findings (the task's table vs. the code, 2026-12-22)
- `OSAllocatedUnfairLock`: no hit left, every lock is already an `NSLock`. Nothing to do.
- `NWPathMonitor`: `NetworkReachability` is in Integration (the composition root, allowed) and SharedAccess sees only `isOnlinePublisher` through its Deps. The seam exists; no change. Combine in that signature goes with KEEP-136.
- NaturalLanguage is in `Icons/Domain/Search/IconText.swift` (icon-name lemmas), not in the voice parser. VoiceInput's own Apple imports (Speech, AVFoundation) sit in `Speech/`, `Siri/` and `Presentation/`, not in Domain or an Api package, so they are outside AC 1 (KEEP-147 owns Android voice).
- Real hits in AC 1's scope, besides Combine: CryptoKit (CoreDomain `MerchantKey`, `OccurrenceID` SHA-1; SQLiteStore `LocalStoreDiagnostics`), `os`/`os.log` (CoreUtilities `Logger`, StorageApi `Bundle+BuildSetting`), UIKit (CoreUtilities `UIApplicationBackgroundTasks`), UserNotifications (CoreUtilities `AppBadgeSetting`, Recurring/Domain `RecurringReminderNotificationCenter`, WalletPayments/Domain `WalletPaymentNotifier`), NaturalLanguage (Icons).
- Already half-seamed: `AppBadgeSetting`, `BackgroundTaskExtending`, `RecurringReminderNotificationCentering` and `NotificationPosting` are protocols; only the Apple implementation sits in the shared package. The work is mostly moving it to Integration.
- Combine: banned by the task only "after KEEP-136" (To Do). The lint keeps it on a separate, off-by-default list, so it is added by deleting one line there.
- KEEP-119 has no task file in `backlog/` and no commits. "The lint check from KEEP-119" is taken to be `ios/scripts/check_module_graph.py` (ADR 0073 rules); the new check goes there.

## Decisions to approve
1. **swift-crypto** (`Crypto`) as a new external dependency of CoreDomain and SQLiteStore, as the task says. On Apple platforms it re-exports CryptoKit, so iOS behavior is the same. Rejected: a hashing protocol with a CryptoKit implementation (the SHA-1 ids are in the synced file; a second code path is a risk), hand-written SHA.
2. **Scope of "shared"** (lint and AC 1): Core except CoreUI, StorageApi, AutomergeStoreApi, SQLiteStore, AutomergeStore, every `*Api` package, every `Sources/**/Domain/` folder. Excluded: CoreUI and AppUI (UI layer: SwiftUI/UIKit stay), AppleFileStorage (Apple by design), Services AppLock/AppReview/Monetization (platform services), DevTools, feature Presentation/Speech/Siri folders.
3. **Logger**: `Logger.shared` keeps its API (127 files call it). Its output goes to a `LogBackend` protocol in CoreUtilities. Default backend: `print` to stderr. Integration installs `OSLogBackend` (os.Logger, same subsystem and `%{public}` format as today) as the first thing at launch. Messages logged before that go to the default backend. StorageApi's `Bundle+BuildSetting` uses `Logger.shared`. Rejected: `#if canImport(os)` in CoreUtilities (the lint would need a carve-out, and it leaves the Apple code in the shared file).
4. **Icons lemmas**: `WordLemmatizing` protocol in Icons; default returns no lemmas (what a language without NL lemma support gives today); `NLWordLemmatizer` in Integration, installed at launch. `IconText.lemmas` becomes a call on the injected value.

## Phases (each: build, tests of touched packages and their importers, commit)
1. **Lint first.** `check_module_graph.py`: `APPLE_ONLY_MODULES` (UIKit, CryptoKit, NaturalLanguage, Network, os, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation, plus `os.log` submodule imports) for the scope in decision 2, Combine on a separate list that is not enforced yet. Tests in `scripts/tests/test_check_module_graph.py`. Run it to get the hit list (this is scope item 1) and write it into the notes.
2. **Crypto.** Add swift-crypto to CoreDomain and SQLiteStore; swap the imports. The existing OccurrenceID/MerchantKey/diagnostics tests and the sync-document contract's test vectors must stay green unchanged.
3. **Logger.** `LogBackend`, default backend, `OSLogBackend` in Integration, install at launch (app entry before any other work); `Bundle+BuildSetting` onto the facade.
4. **Notifications and background time.** Move `UserNotificationBadgeSetter` and `UIApplicationBackgroundTasks` (and their registrations from `Container+CoreUtilities`) to Integration; move `UserNotificationReminderCenter` out of Recurring/Domain to Integration, with the protocol and `RecurringReminderRequest` into RecurringApi; same for WalletPayments' `UNUserNotificationCenter` poster (protocol `NotificationPosting` stays in Domain, implementation to Integration). `SilentBadgeSetter` stays where it is (no Apple import).
5. **Icons lemmas** (decision 4).
6. **Lint on, docs.** Remove temporary exemptions so the lint passes on the codebase; ADR 0081 (Apple-API seams, the allow-list, rejected alternatives); update `doc/ARCHITECTURE.md` (module graph section) and the READMEs of changed packages (Integration, Recurring, StorageApi).

## Failure paths
- Backend not installed: logs go to the default `print` backend, nothing is lost or crashes. A unit test pins that.
- Notification add/remove/badge errors: unchanged; the protocols keep their `throws` and the existing callers' handling and `Logger` lines. The move changes no call site's error handling.
- `NLTagger` has no lemmas for a language: the default lemmatizer's empty result is the same fallback as today.
- Lint false positive in a comment or string: the check reads import lines only (same parser as today's module check).
- No new user-facing error UI; no new analytics.

## Tests per AC
- **AC 1** (no Apple-only import in scope): `check_module_graph.py` run on the codebase exits 0; `test_check_module_graph.py` cases for each scope and the Combine exemption.
- **AC 2** (protocol + iOS implementation registered from Integration, fakes in unit tests): `LogBackend` fake test in CoreUtilities (facade forwards level and text; mirror file still written); `WordLemmatizing` fake in IconsTests (suggester uses injected lemmas; default gives none; the existing lemma tests move to the NL implementation's tests in Integration); Recurring scheduler and WalletPayments notifier tests keep their fakes against the moved protocols; badge and background-task tests use fakes. Integration test that the iOS implementations are what the container resolves.
- **AC 3**: lint test cases (fails on `import UIKit` in a Domain folder and in an `*Api` package, passes on the same import in a feature's Presentation folder and in AppUI); `fastlane lint` on the branch.
- **AC 4**: `fastlane build`, `test_package` for every touched package and importer (CoreDomain, CoreUtilities, Icons, StorageApi, SQLiteStore, Recurring, RecurringApi, WalletPayments, Transactions, Integration), `test_all` once at the end (CoreDomain and CoreUtilities are used everywhere), `cloud_tests` (runs the affected UI suites). No screen changes, so no screenshots.
<!-- SECTION:PLAN:END -->
