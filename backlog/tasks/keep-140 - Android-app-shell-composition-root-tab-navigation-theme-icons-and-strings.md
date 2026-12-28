---
id: KEEP-140
title: 'Android app shell: composition root, tab navigation, theme, icons and strings'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-28T17:48:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-139
  - KEEP-115
  - KEEP-126
references:
  - design/tokens.json
  - ios/doc/decisions/0019-explicit-startup-applaunchtasks.md
  - https://github.com/vpogorelskiy/Keep/pull/28
type: feature
project: android
ordinal: 18000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
An Android app that starts, opens a local space (SQLite + Automerge file in app storage) and shows the tab bar with placeholder or ported tabs. It uses the shared composition, colors, glyphs and strings.

### Scope
1. **Composition root:** Integration (KEEP-119) gets Android registrations behind `#if os(Android)`: storage, the logging, connectivity and scheduler seams (KEEP-137), a no-op analytics service until KEEP-148. Plus a launch sequence matching `AppLaunchTasks` (ADR 0019).
2. **Space bootstrapping:** create or open a local `.wg` file in app storage, hydrate SQLite from it, and write changes back through the sync-document core. Picking a shared file comes in KEEP-142.
3. **Navigation:** the tab bar (Home, Transactions, Add, Budget, Overview) under SkipFuseUI or a Material `NavigationBar`, per the KEEP-132 findings, plus the per-tab routers.
4. **Theme:** Palette colorsets fixed for Skip (floating-point input method, Universal values), driven from the Penpot token export (`design/tokens.json`); light and dark.
5. **Glyphs:** the KEEP-115 manifest generates Android vectors, and the `Image(icon:)` helper (KEEP-126) resolves them on Android. The catalogue PNG icons load from the module assets.
6. **Strings:** the per-package `Localizable.xcstrings` load through `Bundle.module` on Android. Verify plurals and the app-language setting; record the gaps.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The Android app cold-starts on the emulator, creates or opens a local space and shows the tab bar with the Phosphor glyphs
- [x] #2 A transaction written through the shared storage on Android survives an app restart (SQLite and the .wg file agree)
- [x] #3 Colors match the Penpot tokens in light and dark; screenshots are in the notes
- [x] #4 Localized strings, including plurals, show in English and one other app language, or the gaps are recorded with a fix
- [x] #5 fastlane build and test_all stay green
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
Branch = origin/skip, task file taken from main. The user asked to implement without waiting for plan approval.

## Decisions
- **D1 Composition root in `android/`** (`Sources/Keep/Composition/`), not in `Integration` behind `#if os(Android)` (scope item 1 says Integration). Integration imports every feature implementation and the Apple-only services; none of those build for Android until their screens arrive (KEEP-144..147). ADR 0084 records it and the rejected alternative.
- **D2 Local space file provider** in a new package `Services/LocalFileStorage` (Foundation only, ADR 0073 "a provider in its own package"), tested on iOS and Android. One file, `keep.keep` in app storage. Linking a shared file is KEEP-142: its link methods throw.
- **D3 Use cases of iOS-only feature packages** (accounts, categories, currencies, default currency, recurring rules) get small adapters in the app module until those packages build for Android. Transactions' own use cases are the shared ones. The demo data goes.
- **D4 Tabs:** SkipFuseUI `TabView` (Material `NavigationBar`), a `NavigationStack` per tab through `TabNavigationScreen`. Transactions is the ported screen; Home, Budget, Overview and Settings are placeholders; "+" opens a placeholder sheet that in debug builds adds a sample transaction (there is no form until KEEP-144). Feature routers come with the screens.

## Phases
1. `LocalFileStorage`: provider, tests, workspace, test plans, Android block, umbrella, CI test list.
2. Composition root and launch sequence (ADR 0019): logger, storage keys, connectivity, analytics no-op; hydration, default currency, document open with local repair; compaction on pause.
3. Tab shell, placeholders, strings for the tabs.
4. Plurals on Android (ICU `MessageFormat`), app-language setting (locale config), colors and glyphs checked on the emulator, screenshots.
5. APK build in CI (ADR 0083), ADR 0084, READMEs, AGENTS.md, ARCHITECTURE.

The other seams of KEEP-137 (badge, background time, reminders, payment notifications, lemmatizer) have no consumer in the shell; their tasks (KEEP-147, 150) register them.

## Failure paths
- SQLite store can't open even after starting over: `fatalError` with a log line, as iOS.
- Space file can't open: logged and tracked by the store; the local file is repaired from the local store (as iOS, ADR 0033) and retried when the app resumes. If repair fails, Android has no recovery screen: the list shows the local store and `SyncWriteGate` refuses writes. Gap recorded, no new error UI.
- Space file write fails: the store throws `saveFailed` (tracked); the screen that wrote handles it, and the file stays as it was (atomic write).
- Currency setup fails: logged, retried next launch.
- Plural pattern Android can't format: logged, the pattern is shown.

## Tests per AC
- AC1: emulator cold start, screenshot of the tab bar.
- AC2: `LocalSpaceFileProviderTests`; on the emulator add a sample, restart, then delete the SQLite files and restart (the row must come back from the file).
- AC3: compare the colorsets with `design/tokens.json`; light and dark screenshots.
- AC4: plural helper checked on the emulator in English and German; screenshots; gaps in the notes.
- AC5: `fastlane build`, `test_all`.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Also: an Android plural helper over android.icu.text.MessageFormat (plural strings print their ICU format, KEEP-132); check that the catalogue icon license covers Android.

2026-12-28: shell built and checked on an arm64 API 34 emulator.
- AC1: cold start creates keep.keep, seeds 58 categories and 4 accounts, shows the tab bar with Phosphor glyphs.
- AC2: a transaction added from the debug sheet survived a restart; after deleting local-store.sqlite* the launch read it back from keep.keep.
- AC3: backlog/docs/keep-140/{home,transactions}-{light,dark}.png. Content colors are the token colorsets (generate_colorsets.py gives no diff). The top and navigation bar surfaces, and the indicator, are Material defaults until KEEP-144's ColorScheme.
- AC4: backlog/docs/keep-140/search-plural-{en,de}.png; German tab names and titles; the per-app language setting lists the 21 languages (locales_config.xml).

Deviations from the description and plan:
- Composition root in android/, not Integration (ADR 0084); tabs use AndroidTabScreen.
- No ICU plural helper: skip-android-bridge formats plurals when one integer is interpolated, so the Assets and Transactions accessors use String(localized:). Convert the other plural accessors (Budgets, Categories, Currencies, Export, IconPicker, Overview, Recurring, Tags) with their screens; categories.delete.summary_with_subcategories has two substitutions and needs its own check.
- Connectivity and the other KEEP-137 seams have no consumer in the shell: not registered. No analytics SDK.
- Icon licence: the catalogue licence allows use inside a built app with attribution, so it covers Android; the Android About screen must carry the icons8 attribution. Phosphor is MIT.

Gaps left, with the fix:
- Locale.current is en_001 in native Swift: month names, number formats and week start stay English. Fix: give the shared formatters and AppCalendar the device locale from Java (DeviceLocale already reads it for the default currency). Needs its own task.
- SkipUI announces symbol images by asset name (glyph.gear.bold) to TalkBack. Fix: patch or upstream SkipUI to honor label/decorative. Needs its own task.
- SwiftUI \.calendar is unavailable: period pickers follow the device calendar.
- Settings is a placeholder sheet; design/android.md wants a pushed screen (with the Settings screen). Long press on + is KEEP-147. No recovery screen when the document repair fails.

2026-12-28: the APK job planned in phase 5 was tried and removed. Gradle runs 'skip plugin --prebuild', which needs xcrun (it builds for arm64-apple-ios), so a Linux runner can't build the app. A macOS runner with Xcode 27.2 could; follow-up if wanted. ADR 0084 records it. build and test jobs passed on PR 28.

DoD: #2 no iOS screen changed (only two plural accessors), so no UI suite ran; Android screenshots are in backlog/docs/keep-140 and there is no Android Penpot board for the placeholders. docs/contracts is unchanged: the file format and analytics events are the same.

2026-12-28, at the user's request, outside the ACs: the task workflow changed. The PR opens ready for review after the last phase commit, the iOS and Android test runs end the implementation, and /merge-pr only merges and cleans up (backlog-task and merge-pr skills, AGENTS.md files, ADR 0054).
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Android demo list is replaced by a real shell: a composition root in android/ with the launch work (ADR 0084), a new Services/LocalFileStorage package for a space file in app storage, the tab bar with Phosphor glyphs and TalkBack names, the Transactions list on SQLite and Automerge, shell strings in 21 locales, the per-app language setting and plurals that Android formats.

Verified: fastlane build, test_all and lint; LocalFileStorage tests on iOS and Android; build-packages.sh; by hand on an arm64 API 34 emulator (cold start, restart, SQLite rebuilt from the space file, light and dark, English and German). PR 28 is for skip.

Follow-ups (not created): a locale for Foundation formatting (Locale.current is en_001); SkipUI announcing symbol images by asset name; the APK build in CI on a macOS runner; the other plural accessors with their screens.
<!-- SECTION:FINAL_SUMMARY:END -->
