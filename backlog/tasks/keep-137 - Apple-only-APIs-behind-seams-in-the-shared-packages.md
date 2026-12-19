---
id: KEEP-137
title: Apple-only APIs behind seams in the shared packages
status: To Do
assignee: []
created_date: '2026-12-01T12:27:00Z'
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
