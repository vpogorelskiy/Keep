---
id: KEEP-046
title: Flutter migration
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - tech
milestone: m-6
dependencies: []
project: shared
ordinal: 41000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
High-level, PR-by-PR plan for moving Keep from the native iOS codebase (`ios/`) to a single
Flutter codebase (`flutter/`) that ships on iOS and Android.

Work so far: Orca workspace `Flutter-migration` (branch `vpogorelskiy/Flutter-migration`).

### Goals and ground rules

- **One codebase for iOS and Android.** Native code exists only at the platform edges: iCloud,
  App Intents, speech recognition, and optionally the tab bar.
- **Small, independently mergeable PRs.** Every PR builds and passes CI, includes tests for what it
  adds, and leaves the app runnable. No long-lived migration branch.
- **The native iOS app stays in production until cutover.** `ios/` is touched only for
  cross-platform compatibility fixtures (M3) and the final freeze and removal (M8).
- **The data format is frozen during migration.** The Flutter app reads and writes the *same*
  Automerge document as the Swift app. Format changes wait until after cutover.
  - Example: `Money.amount` stays `double`, and root-map keys stay the Swift type names.
- **Android ships first.** Android has no existing users, so it can go to Play internal or closed
  testing as soon as sync works. iOS switches over only at full parity.

### Target stack

| Concern | Choice |
|---|---|
| Monorepo | Dart pub workspaces + melos (scripts, CI fan-out) |
| Modules | `packages/{core,services,features}/<name>` + `<name>_api` (interfaces/models only), mirroring the SPM layout |
| DI and state | Riverpod (providers as the Factory `Container` equivalent; `ProviderScope(overrides:)` in tests) |
| Local cache | SQLite via drift (rebuildable projection of the Automerge document) |
| CRDT | Automerge Rust core through a thin app-specific crate (`keep_automerge`) + `flutter_rust_bridge` |
| Native bridges | Pigeon (typed platform channels) |
| Navigation | go_router |
| Charts | fl_chart |
| Localization | ARB + `gen-l10n`, converted from `Localizable.xcstrings` by a script |
| Tests | `test` + `mocktail`, widget and golden tests, Patrol for on-device E2E |
| Lint | `very_good_analysis` or `flutter_lints` (strict), plus a dependency-boundary check |
| Release | Fastlane lanes per platform (reuse the existing iOS setup) |

Module dependency rules carry over from iOS:
- Features depend on other features' `_api` packages only.
- Cross-module use cases are registered in the app package (as in `Container+AppUI`).
- A CI script fails the build on forbidden `pubspec.yaml` dependencies.

### Risks

| Risk | Mitigation |
|---|---|
| Automerge binding gaps or format drift between Swift and Dart | Early spike, a shared format spec, two-way fixture tests in CI on every PR touching storage |
| Rust toolchain complicates CI and builds | Prebuilt artifacts cached per crate version; `cargokit` via `flutter_rust_bridge` |
| Liquid Glass fidelity on iOS | Decide in M7 with an on-device comparison; platform-view fallback |
| Android speech: offline models are missing on some devices | Detect and prompt for language-pack download; fall back to online recognition with user consent |
| iOS upgrade path breaks entitlements, iCloud or purchases | Keep all identifiers; dedicated upgrade test (PR 36); phased release |
| Scope creep from feature work during migration | New features land in Flutter only after M2; native iOS gets fixes only |

### Definition of done per PR

- `melos run analyze` and `melos run test` are green, and coverage for touched packages doesn't drop.
- New packages follow the `<name>` / `<name>_api` split, and the boundary check passes.
- New strings are in ARB with existing translations carried over.
- The app launches on both an iOS simulator and an Android emulator.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 M0–M2: an offline single-device Flutter app with all core features runs on iOS and Android.
- [ ] #2 M3: Swift-produced fixture documents are read and written back losslessly by Dart, in CI on every storage PR.
- [ ] #3 M4: sync works over iCloud and Google Drive, and Android is in Play internal testing.
- [ ] #4 M5–M7: voice input, automation entry points, tips, export, analytics, accessibility and an E2E suite reach parity on both platforms.
- [ ] #5 M8: the Flutter iOS app upgrades over the latest App Store build with data, iCloud and purchases intact, ships through a phased release, and native `ios/` code is removed.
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
Each bullet is roughly one PR. Sizes are relative: S < 1 day, M 1–3 days, L about a week.

#### M0: Foundation
1. **Workspace scaffold (S).**
   - Adds `flutter/` with the pub workspace, melos, and analysis options.
   - Adds the `app` package with flavors (debug / beta / prod), using the same bundle IDs as iOS and new Android application IDs.
   - Adds an empty tab shell and a CI job that runs `analyze` + `test`.
2. **Core packages (M).**
   - `core_domain`: entities, enums and value objects ported 1:1 from `CoreDomain`.
   - `core_utilities`.
   - DI bootstrap.
   - The dependency-boundary check script.
3. **Localization (S).**
   - A script converting `Localizable.xcstrings` and the per-package strings to ARB.
   - `gen-l10n` wiring.
4. **Design system (M).**
   - `core_ui`, `palette`, `icons` (ColorfulIcons only, since Stickers is legacy) and `assets`.
   - Adaptive building blocks: iOS look vs Material 3 on Android.
   - Golden tests.

#### M1: Local data (no sync yet)
5. **Storage API + drift implementation (M).**
   - Repository interfaces in `storage_api` (mirroring `StorageApi`) and the drift schema.
   - In-memory database tests.
6. **Accounts vertical slice (M).** List, create, edit and delete accounts. This proves the module pattern, DI, navigation and widget tests end to end.

#### M2: Core features on the local store
7. **Categories (M).** Includes parent/child categories.
8. **Transactions: list + add/edit (L).**
   - Port the *current* add-transaction form only. The old `AddTransactionScreen` stays in iOS for A/B purposes and is not ported.
9. **Tags, Projects (M).**
10. **Currencies (M).** Includes the currency list from `scripts/fetch_currencies.py` and exchange rates.
11. **Favorites + frequent transactions (M).**
12. **Overview (M).** Summaries and the category pie chart.
13. **Settings (S).**

*At this point there is a usable offline single-device app on both platforms.*

#### M3: Automerge (the critical path; start the spike in parallel with M1)
14. **`keep_automerge` Rust crate + `flutter_rust_bridge` (L).**
    - Prebuilt binaries for iOS (xcframework) and Android (arm64/armv7/x86_64), built in CI.
    - Minimal API: load/save, incremental save, merge, read the tree, apply a diff.
15. **Document format spec + compatibility fixtures (M).**
    - Write `doc/document-format.md` from `DocumentSchema.swift`: root maps, field groups, set fields, derived fields, tombstones.
    - Add a Swift test that exports fixture documents into `flutter/test_fixtures/`, and Dart tests that read them and write documents back for the Swift side to verify.
16. **`automerge_store`: document → SQLite projection (L).**
    - Full rebuild on open, then incremental updates from document changes.
    - Ports `AutomergeEntityReader`, `DocumentChangeExtractor` and `Tombstones`.
17. **Write path (L).**
    - Local edits go to the document (diff writer, field groups, set fields), then project into SQLite.
    - Ports `AutomergeDiffWriter`, `DocumentConflictResolver` and the lifecycle manager.
    - The repositories from M1 now sit on top of this.

#### M4: Sync
18. **`sync_api` + local-folder transport (M).**
    - A `SyncTransport` interface (list/read/write/watch-or-poll blobs).
    - A sync engine (pull → merge → push, foreground and background triggers).
    - A filesystem transport for tests.
19. **Google Drive transport (L).** Google sign-in, Drive v3 `appDataFolder` (or a user folder), and offline/retry handling.
20. **iCloud transport (M).**
    - A Pigeon plugin wrapping the ubiquity container and `NSFileCoordinator`, reusing the logic from `DocumentFileManager`, `BookmarkStore` and `CloudSharingCoordinator`.
    - Hidden on Android.
21. **Switching sync providers (M).** Move the document between iCloud ↔ Google Drive ↔ local, in Settings.
22. **Android internal testing release (S).** Fastlane lane and Play Console setup. *Android goes to testers here.*

#### M5: Voice input and automation
23. **Voice parser port (M).** `VoiceTransactionParser` and `VoiceTransactionDraftCreator` in Dart, with the Swift test cases ported.
24. **Speech recognizer plugin (M).**
    - Pigeon `VoiceRecognizer` with streaming partial results and language selection.
    - iOS: `SpeechAnalyzer`/`SpeechTranscriber` on iOS 26+, falling back to `SFSpeechRecognizer` with on-device recognition required.
    - Android: `createOnDeviceSpeechRecognizer` (API 31+), falling back to the default recognizer with prefer-offline.
25. **Voice input UI (M).** Recording screen, language picker and draft review.
26. **iOS App Intents (M).**
    - The Swift intents (log expense/income, shortcuts provider) write to an App Group pending-drafts queue, and the Dart side imports it on launch or foreground.
    - Parity with the current Siri phrases.
27. **Android entry points (M).** App shortcuts, a Quick Settings tile, a share target and an exported intent for automation apps. AppFunctions is a later option.

#### M6: Monetization and services
28. **Tips (M).**
    - `in_app_purchase` (StoreKit 2 / Play Billing), with the iOS tip product IDs (`Products.storekit`); Android tips through Play Billing.
    - No entitlements or gates: tips unlock nothing (ADR 0045).
29. **Tip jar entry points (S).** Port the Support Keep sheet and its entry points, with the release switch (`KEEP_TIPS_ENABLED`, ADR 0045).
30. **Export (M).** Port the export feature and share it through the system share sheet.
31. **Analytics + app review (S).** `firebase_analytics` (same Firebase project, with an added Android app) and `in_app_review`.

#### M7: iOS parity and polish
32. **Liquid Glass tab bar (M).** Pick one of the shader-based glass package or a native `UITabBar` platform view, based on an on-device comparison.
33. **Accessibility pass (M).** Dynamic Type, VoiceOver/TalkBack labels, contrast.
34. **E2E suite (M).** Patrol flows (onboarding, add transaction, voice → draft, sync round trip) on both platforms in CI.
35. **Performance budget (S).**
    - Measure IPA/APK size, cold start and idle memory against the native app.
    - Record the numbers in `doc/` and fail CI on size regressions.

#### M8: iOS cutover
36. **Upgrade compatibility (M).** The Flutter iOS app keeps:
    - the same bundle ID, team, iCloud container, App Group, keychain group, StoreKit products and entitlements files;
    - its first launch over an existing install opens the existing Automerge document and rebuilds the SQLite cache. SwiftData data is ignored, and the document is the source of truth.
    - Tested by upgrading from the latest App Store build.
37. **TestFlight beta → phased App Store release (S).**
38. **Freeze and remove `ios/` (S).** After one stable release cycle, remove native app code. Keep only the Swift sources that the iOS host app still needs (intents, plugins).

### Dependencies and parallelism

```
M0 ─► M1 ─► M2 ─────────────┐
 └──► M3 (spike early) ─────┴─► M4 ─► Android beta ─► M5 ─► M6 ─► M7 ─► M8 iOS cutover
```

- **Start the Automerge spike (PR 14) right after M0.** It is the go/no-go risk for the whole
  plan. If the Swift-produced fixtures can't be read and written back losslessly, stop and revisit.
- M5 parser work (PR 23) is pure Dart and can slot in anywhere after M0.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Imported from the untracked `docs/MIGRATION_PLAN.md` on 2026-11-07, unchanged. Check these points against the repo before starting; they conflict with work done since the plan was written:
- **Money:** the plan says `Money.amount` stays `double`. KEEP-044 (Done) stores amounts as integers; the contract is `Int` (`docs/contracts/sync-document.md`, ADR `ios/doc/decisions/0014-money-amount-int64.md`).
- **Document format spec (PR 15):** it already exists as `docs/contracts/sync-document.md`. Extend that instead of writing `doc/document-format.md`.
- **Favorites (PR 11):** favorites are local-only and no longer in the Automerge document (KEEP-043).
- **Local store:** KEEP-045 (Replace SwiftData with SQLite) changes what PR 36's "SwiftData data is ignored" means for the upgrade path.
- **Scope:** the plan is ~38 PRs, but one task = one PR. Split it into tasks per PR or milestone, with this one as the umbrella, before implementing.
<!-- SECTION:NOTES:END -->
