---
id: KEEP-026
title: Check concurrency, MainActor isolation and main-thread hangs
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
updated_date: '2026-11-12T11:45:00Z'
labels:
  - tech
milestone: m-1
dependencies: []
project: ios
ordinal: 26000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
From the former `ios/doc/Release todos.md`, section "Technical features". The Swift 6 migration is a separate task.

## Goal
Find work that blocks the main thread or races at launch, move what doesn't belong on the main actor off it, and add automated checks so it doesn't come back. Measure first, then review only what the tools turn up plus the known hotspots below.

## Trigger: Settings stuck on a spinner after a fresh TestFlight install
Right after a fresh install of a beta build, opening Settings immediately showed an endless loading indicator until the app was restarted. Reinstalling the same build did not reproduce it, so it looks like a launch-time race.

Leads (none confirmed):
- `SettingsScreen` has no loading state of its own: its `onAppear` only reads UserDefaults (`refreshCloudSharingStatus`, `refreshCurrencyValues`). The spinner was more likely the screen behind it (Transactions/Overview `ProgressView`), or something waiting on `AppLaunchTasks`.
- ADR 0019: `AppLaunchTasks.run()` **waits for premium (StoreKit entitlements) before the document opens**. A slow or stuck StoreKit check on a fresh install would hold everything after it.
- A spinner that keeps turning doesn't prove the main thread is free (the animation runs outside the app's main thread). Two failure types: a main-thread hang (taps do nothing) vs. an `await` / continuation that never finishes (UI stays responsive).

## Known hotspots to review
- About 20 `MainActor.assumeIsolated` calls in Factory DI registrations (`AppUI/DI/Container+AppUI.swift`, `Container+VoiceInput.swift`, `CurrenciesViewsFactoryImpl`, `IconPickerViewsFactoryImpl`, `SpeechRecognizerService`): they trap if resolved off the main thread.
- About 10 `@unchecked Sendable` types (`IconCatalog`, `IconSearch`, `IconSuggester`, `CurrencyPreferencesStore`, `GetCurrenciesUseCaseImpl`, `SetDefaultCurrencyUseCaseImpl`, `UserDefaultsStorage`, `AccountsCurrencyAccountsProvider`): confirm each is thread-safe or make it an actor / `@MainActor`.
- `UIDocument` / `NSFileCoordinator` / ubiquity-container access (`AutomergeStore`, `StorageApi/AutomergeUbiquityPaths.swift`): Apple says these can block for a long time and must stay off the main thread.
- The order of the `AppLaunchTasks` steps and what each awaits; every `withChecked(Throwing)Continuation` (a continuation that never resumes = endless spinner).

## Current state
App target `SWIFT_VERSION = 5.0`; no package turns on strict concurrency. The code has no `OSSignposter` signposts.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Main Thread Checker and Thread Performance Checker are on in `ExpenseTracker.xctestplan`, set to fail or pause on issues, and the unit and UI suites run clean (or each remaining warning is fixed or listed in the task notes)
- [ ] #2 A Thread Sanitizer test configuration exists and has been run once; data races found are fixed or listed in the task notes
- [ ] #3 Every package builds with `-strict-concurrency=complete` as warnings; the warnings are fixed or listed in the task notes with the follow-up they belong to (Swift 6 migration or this task)
- [ ] #4 A UI test covers the reported issue: cold launch, open Settings right away, Settings content (not a spinner) appears within a time limit
- [ ] #5 A second variant of that test keeps the real launch path for premium (StoreKit through `Products.storekit`) instead of fixture shortcuts, so a stuck StoreKit check can show up
- [ ] #6 Both tests pass 50 repeated runs (`xcodebuild -test-iterations 50 -run-tests-until-failure`, or the test plan's repetition mode), or the failure is reproduced, its root cause found and fixed
- [ ] #7 A Time Profiler trace with the Hangs instrument, recorded on a real device during cold launch then Settings, Overview, Transactions and Add transaction, shows no hang over 250 ms, or each one is fixed or listed in the task notes
- [ ] #8 Each known hotspot in the description was reviewed: `MainActor.assumeIsolated` DI registrations, `@unchecked Sendable` types, UIDocument/NSFileCoordinator/ubiquity calls, `AppLaunchTasks` awaits and continuations; the outcome for each is in the task notes
- [ ] #9 `OSSignposter` intervals cover each `AppLaunchTasks` step, document open and hydration
- [ ] #10 At least one XCTest performance test (`XCTApplicationLaunchMetric` and/or `XCTOSSignpostMetric`) measures launch and the first screen transition, with a recorded baseline
- [ ] #11 Hang Detection on device (Settings → Developer) and Xcode Organizer → Hangs for TestFlight builds are described in an iOS doc as the way to catch hangs from real use
- [ ] #12 An ADR records the concurrency decisions (what stays on the main actor, what moved off it, the checks kept in CI) and the rejected alternatives
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Order: measure, then make the compiler list the problems, then review only what turned up, then guard against regressions.

1. **Runtime checkers in tests.** Turn on Main Thread Checker and Thread Performance Checker in `ios/ExpenseTrackerTests/ExpenseTracker.xctestplan` (fail or pause on issues). Add a separate Thread Sanitizer configuration (it is slow, so keep it out of the default run). Run the unit and UI suites through Fastlane and record the findings.

2. **Tests for the reported issue (the Settings spinner).**
   - UI test `testOpenSettingsImmediatelyAfterColdLaunch`: launch, tap Settings without waiting for the first screen to settle, assert that the Settings list (`UITestIdentifiers.Settings.list`) exists within a time limit (e.g. 5 s) and that no spinner is visible.
   - A variant that doesn't use fixture shortcuts for the launch path: real `AppLaunchTasks` order, premium through the `Products.storekit` configuration. If the UI test launch configuration can't do that, add a launch argument that keeps it.
   - A unit test of `AppLaunchTasks` with fake services whose `start()` is slow or never returns: it checks what the UI waits on. A stuck premium check must not block opening the document forever (needs a timeout or fallback; that decision goes to the ADR).
   - Run both UI tests with `xcodebuild -test-iterations 50 -run-tests-until-failure`, through Fastlane `xcargs`, on the simulator and on a device if one is available.
   - If it reproduces: before the fix, record a Time Profiler + Swift Concurrency trace to tell a main-thread hang from an await that never finishes.

3. **Compile-time checks.** Turn on complete strict-concurrency checking as warnings (`.enableExperimentalFeature("StrictConcurrency")` on the current 5.9 tools version, `SWIFT_STRICT_CONCURRENCY = complete` in the app target) in every package and the app target. Sort the warnings: fix the ones about main-thread isolation and launch order in this task; leave the rest to the Swift 6 migration, listed in the notes.

4. **Device profiling.** On a real device, run `xcrun xctrace record --template 'Time Profiler' --attach <pid> --time-limit 60s --output <file>.trace` (Hangs instrument included) while doing cold launch → Settings → Overview → Transactions → Add transaction, plus `App Launch` and `Swift Concurrency` traces of launch. Export the hangs table with `xcrun xctrace export --input <file>.trace --toc` / `--xpath`. Fix hangs over 250 ms, or list them in the notes.

5. **Targeted review.** Go through the known hotspots in the description and whatever steps 1–4 turned up. Move work that doesn't belong on the main actor off it (file coordination, ubiquity lookups, icon catalogue loading, currency data) and make the `@unchecked Sendable` types safe.

6. **Regression guards.** Add `OSSignposter` intervals (subsystem = app bundle id, category `Launch` / `Document`) around the `AppLaunchTasks` steps, document open and hydration. Add a performance test with `XCTApplicationLaunchMetric` and `XCTOSSignpostMetric` (launch → first screen, opening Settings) and record its baseline. Keep the checkers on in the test plan.

7. **Docs.** ADR (concurrency rules, launch-time timeout or fallback, rejected alternatives). Add a short "Finding hangs" section to the iOS docs: on-device Hang Detection, Organizer → Hangs for TestFlight, the `xctrace` commands above. Update `ios/AGENTS.md` or a rule if a convention changes (e.g. "no `assumeIsolated` in DI").
<!-- SECTION:PLAN:END -->
