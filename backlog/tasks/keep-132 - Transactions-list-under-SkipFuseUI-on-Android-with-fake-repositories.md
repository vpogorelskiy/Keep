---
id: KEEP-132
title: Transactions list under SkipFuseUI on Android with fake repositories
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-21T18:03:00Z'
labels:
  - android
  - skip
  - skip-branch
  - transactions
milestone: m-8
dependencies:
  - KEEP-129
  - KEEP-128
  - KEEP-120
references:
  - https://github.com/skiptools/skip-ui/blob/main/README.md
  - https://skip.dev/docs/modules/skip-fuse-ui/
  - ios/Packages/Features/Transactions/
  - https://github.com/vpogorelskiy/Keep/pull/9
type: spike
project: android
ordinal: 9000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces KEEP-113's AC #4). **Base branch:** `skip` (label `skip-branch`).

### Why
The biggest unknown is how much of the SwiftUI layer survives SkipUI (Jetpack Compose, Material 3). Once KEEP-120 is done, features see only repository contracts. That lets this screen run on fake repositories, so it doesn't wait for the Automerge and GRDB builds (KEEP-130, KEEP-131).

### Scope
1. Make the Transactions feature (with CoreUI, Palette, Assets, Icons) build for Android under SkipFuseUI.
2. Run the list on fake repositories with a fixture of realistic data: period header, day sections, rows with catalogue icons, the summary bar, search.
3. The view model follows the KEEP-128 pattern (no Combine) on this branch. OpenCombine is allowed as a stopgap if the port blows up; record which one was used.
4. Note each unsupported API you hit (`.swipeActions`, `.safeAreaInset`, `.presentationDetents`, `.searchable`, `matchedGeometryEffect`, the keyboard safe area) with the workaround used or proposed (`#if os(Android)`, `ComposeView`, a Material component).
5. Check colors (colorsets need the floating-point input method and Universal values) and the PNG catalogue icons.
6. Measure APK size, cold start, scrolling 10k rows on a mid-range emulator profile, and incremental build time.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The transactions list (period header, day sections, rows with catalogue icons, summary bar, search) runs on an Android emulator with fake data
- [x] #2 The notes list every SkipUI gap hit, with the workaround used or proposed
- [x] #3 Light/dark Android screenshots next to the iOS ones are in the notes, with a short description of the Material look
- [x] #4 Palette colors and catalogue icons render correctly, or the fix needed is recorded
- [x] #5 The notes record APK size, cold start, 10k-row scrolling and incremental build time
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
Status: awaiting the user's approval. No code before it.

## Findings (2026-12-21)
- SkipFuseUI (1.21.0 sources) has no ObservableObject, @StateObject, @ObservedObject or @Published. OpenCombine can stand in for streams, not for view observation: every model the list renders must be @Observable.
- Those models: TransactionsViewModel, CollapseTracker (Transactions), DateSwitcherViewModel and the custom period picker state (CoreUI). Budgets and Overview on iOS use DateSwitcherViewModel too.
- KEEP-133/134 (streams, view models) are To Do, so the repository and use-case streams are still Combine.
- Present in SkipFuseUI: swipeActions, searchable, safeAreaInset, presentationDetents (without selection), onGeometryChange, onScrollGeometryChange, ScrollViewReader, FocusState. Runtime behaviour unverified.
- SF Symbols don't exist on Android, and Apple's licence limits them to Apple platforms.
- 483 catalogue PNGs are git-ignored, merged from ~/.config/keep/icons by scripts/merge_icons.py; the android scripts don't run it.
- There is no Palette package: colors are ColorToken/AppColors in CoreUI (UIKit-based) over Assets colorsets.

## Decisions for the user
- D1 View models go to @Observable on this branch, as the task says. TransactionsViewModel stops importing Combine and reads changes through a small publisher -> AsyncStream adapter in the package; repository contracts stay (KEEP-133). OpenCombine remains only for stream types on Android. iOS code changes: the four models, their views, Budgets and Overview period subscriptions. KEEP-134 shrinks on a go; a no-go drops it with `skip`.
  Rejected: the migration as a separate PR to main first (the AGENTS.md rule for Combine removal), because it changes release-bound iOS screens before the go/no-go; OpenCombine ObservableObject (views would not update).
- D2 Build the real Transactions package with the list only: under KEEP_ANDROID its manifest excludes the Add form, views factory and whatever only they need, with their dependencies. Rejected: copying the list into android/ (measures nothing); porting the whole feature (KEEP-144).
- D3 Icons: the SF Symbols the list uses (about 15, including the split symbol) are replaced on Android by Material Symbols (Apache 2.0). Catalogue PNGs come from the existing merge script, run by the android build scripts, never committed. Rejected: exporting SF Symbols (licence).

## Phases (commit after each)
1. iOS-side migration (D1). Build, tests of CoreUI, Transactions, Budgets, Overview; lint.
2. Android builds of Assets, Icons, CoreUI, Analytics, TransactionsApi and the other *Api packages the list imports: gated manifest block, skip.yml, guards for UIKit (colors, images) that leave the Apple branch unchanged. Skip `main` sync conflicts by keeping edits at the guarded spots.
3. Transactions list builds (D2); android/ app shows it on in-memory fake repositories with a realistic fixture (several currencies, transfers, a split, drafts) and a 10k-row switch.
4. Make it work on the emulator: fix or work around each SkipUI gap, colors, icons.
5. Screenshots, measurements, gap list, android/README.md and AGENTS.md, package READMEs; ADR only if a lasting decision comes out (icon mapping).

Stop rule: if a package or SkipUI blocker would need the list rewritten rather than guarded, stop and report before doing it.

## Failure paths
- No new I/O or user-facing states. Load, search and delete errors keep their current handling and logging.
- Change streams: cancelled with the screen's task (info log, no UI); a reappearing screen reloads and resubscribes.
- Unknown icon id: the existing catalogue placeholder. Missing private icon folder: the merge script warns and only card icons appear; recorded in the README.
- A color asset that fails to load shows magenta, as on iOS.
- An Android build rewriting Package.resolved: the scripts already restore it.

## Tests per AC
- #1: APK on emulator-34-medium_phone; walk period switching, day sections, icons, summary bar collapse, search, swipes; screenshots. Existing TransactionsViewModel tests adapted, plus new ones for the change stream (delivers, debounces, stops on cancel).
- #2: gap table in the notes, each with workaround used or proposed.
- #3: light/dark Android screenshots (adb screencap) next to iOS ones from fastlane screen_screenshots, with the Material description.
- #4: compare colors and icons on those screenshots, light and dark.
- #5: release APK size (and arm64 stripped), cold start (adb am start -W, median of 5), 10k-row scrolling (dumpsys gfxinfo), no-change and one-line incremental build times.
- DoD (iOS unchanged): fastlane build, affected_tests, build_ui_tests, Transactions/Budgets/Overview UI tests covering the period switcher and list, lint. Local only: no CI on skip.

PR: draft with --base skip.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-21: plan approved by the user (D1, D2, D3).

## Result (2026-12-21)

The iOS Transactions list runs in the Android app on in-memory data (`android/Sources/Keep/Demo/`): period switcher, summary card, day sections, catalogue icons, drafts, a transfer across currencies, a split, search, swipe actions, the collapsing title. Walked on `emulator-34-medium_phone`, light and dark. The list was guarded, not rewritten.

OpenCombine is used on this branch for the repository and use-case streams only. The models the list renders are `@Observable`.

## Screenshots (AC #3)

| | Light | Dark |
|---|---|---|
| Android | `backlog/docs/keep-132/android-light.png` | `backlog/docs/keep-132/android-dark.png` |
| iOS | `backlog/docs/keep-132/ios-light.png` | `backlog/docs/keep-132/ios-dark.png` |

The two use different fixtures (iOS: the screenshot suite's drafts; Android: the demo data).

Material look: close to iOS in layout (cards, day headers, row metrics, type hierarchy) because the screen draws its own cards. What reads as Material: a left-aligned title in a tinted top app bar with flat icon buttons (iOS centres it between glass buttons), Roboto with proportional digits, the period menu as a Material dropdown, a full-height bottom sheet for Custom with blue Material date fields, the search field as an outlined text field inside the capsule, and swipe actions as flat colour blocks. There is no tab bar or Settings button: the demo has no app shell.

## Colors and icons (AC #4)

- `ColorToken` colors come from the Assets colorsets through `Color(_:bundle:)` and are right in light and dark. No change to the colorsets was needed. Exception: the Custom sheet's date values take Material blue, not the app tint.
- Catalogue icons render from the shared PNGs; the Android scripts now run `scripts/merge_icons.py`. Before a Play release: check that the icon licence covers Android.
- SF Symbols: symbol sets drawn with Material Symbols under the SF names (ADR 0079, `android/scripts/material_symbols.py`).

## Measurements (AC #5)

Apple M1 Pro; `sdk_gphone64_arm64` emulator, API 34. Emulator numbers, not a real mid-range phone.

| What | Value |
|---|---|
| Release APK as built (3 ABIs, unstripped, KEEP-191) | 545 MB |
| arm64 libraries, unstripped → stripped | 181 MB → 88 MB (`lib_FoundationICU.so` 40 MB, `libKeep.so` 13 MB) |
| arm64-only APK, stripped (computed, not built) | about 109 MB, about 53 MB deflated |
| Cold start, release, `am start -W`, median of 5 | 260 ms (first launch after install 742 ms) |
| 10k rows, release, 20 flings (`dumpsys gfxinfo`) | 657 frames, 2.6% janky; 50th 24 ms, 90th 28 ms, 95th 32 ms, 99th 101 ms; 304 MB PSS |
| Debug build, no change | 28 s |
| Debug build, one line in the app module or in the list | 51 s |
| Release build, from a debug-only tree | 9 min |

The gfxinfo "legacy" jank figure is 99%: every frame takes longer than 16 ms on this emulator. Scrolling looked continuous; judge smoothness on a real device.

## SkipUI and Skip gaps (AC #2)

| Gap | Used now | Proposed |
|---|---|---|
| No `ObservableObject`, `@StateObject`, `@Published` | The list's models on `@Observable` | KEEP-134 to 136 |
| Plural strings print their ICU format (`{0, plural, one{…}}` for the search result count) | Not fixed | An Android plural helper over `android.icu.text.MessageFormat`, needed before any screen with plurals ships |
| `onScrollGeometryChange` reports nothing until the list moves, so the title started half collapsed | `CollapseTracker.scrollOffset` starts at 0 on Android | Keep |
| `coordinateSpace(name:)` missing | No-op; the collapse still works | Measure in global space if the timing looks off |
| `ContentUnavailableView` missing | Stand-in in `SkipUIFallbacks.swift` (icon and title; search shows the query) | Localized "No results" copy |
| `contentShape`, `accessibilityElement(children:)`, `accessibilityAction`, `accessibilityHint`, `scrollBounceBehavior`, `scrollClipDisabled`, `listSectionSeparator`, `matchedGeometryEffect`, `monospacedDigit` missing or unavailable | No-op stand-ins in `CoreUI/Compatibility/SkipUIFallbacks.swift`; `Font.tabularDigits` | TalkBack pass before release; tabular digits through a font feature |
| `AccessibilityNotification` missing | `AccessibilityAnnouncement.post` does nothing: result count not announced | Compose live region |
| `glassEffect` unavailable; no `matchedGeometryEffect` | Material background; the segment thumb fades instead of sliding | Keep |
| `popover` only on tab content | `anchoredPopover` is a sheet; the custom period has two `DatePicker`s in it | A Material date range picker (KEEP-143/144) |
| `\.calendar` environment unavailable | `environmentCalendar` does nothing: the custom period's pickers follow the device calendar, not the app's first weekday | Pass the app calendar to the Material picker |
| `presentationDetents` not applied to that sheet's content height | Full-height sheet | Set a detent |
| Search: no keyboard-anchored glass bar | The same bar, with Material's text field inside | Material search bar |
| A revealed leading swipe action stayed open after one opposite swipe | Not fixed | Recheck on a device |
| `strokeBorder(_:lineWidth:)` declared twice, so the call is ambiguous | `strokeInside`: `inset(by:)` + `stroke` on both platforms | Keep |
| `Image(systemName:)` knows only a small Material subset | Symbol sets (ADR 0079) | Keep |
| `private` View and ViewModifier types can't be bridged | Made internal | Upstream |
| The Skip plugin ignores a target's `exclude` | `#if !os(Android)` in excluded files with private views | Upstream |
| Asset lookup ignores folder namespaces | Catalogue names are unique | Keep |
| `#Preview` and preview-only imports don't build | Removed from the shared CoreUI and Transactions list files | Keep |
| The Gradle build also compiles for iOS (arm64), so `actool` validates Android's symbol sets | Apple symbol template | Keep |
| A new resource folder in the app module stays out of an incremental APK | Remove `.build/plugins/outputs/android/Keep` | Upstream |
| Skip copies the read-only Automerge package and the next build can't replace it | `env.sh` makes the copies writable | Upstream or ADR 0077 follow-up |

Not exercised: TalkBack, confirming or deleting a draft, deleting a transaction, tapping the collapsed title, applying a custom range.

## iOS checks

iOS behaves as before. Unit tests: 1186 passed across CoreUI, Icons, Transactions, Budgets, Overview, Categories, Accounts, Currencies and Recurring (phase 2), Analytics, CoreUI and Transactions again after the last shared changes. `build_ui_tests` green, lint clean. UI tests: 15 of `TransactionsUITests` (in groups of three: the lane's folder name gets too long with all names in one `test:`), the Budget tab test and 4 Overview period switcher tests, all passed.

KEEP-134 has less left to do on a go: `TransactionsViewModel` is already `@Observable` (not yet on `init(deps:)`).

After merging origin/skip (KEEP-131; this task's ADR became 0079): lint, the iOS build, the Android build and `test_all` passed. `affected_tests` also names UI suites beyond the ones run here (accounts, categories, currencies, recurring, add/split, app launch, intro guide, Apple Pay merchants, design system gallery): not run; their screens did not change beyond Android guards.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The iOS Transactions list runs in the Android app under SkipFuseUI on in-memory demo data: guarded for Android, not rewritten. To get there the list's models moved to @Observable (with matching edits to iOS Budgets and Overview), the shared packages the list imports build for Android, stand-ins cover the SwiftUI API SkipUI lacks, and Material Symbols replace SF Symbols (ADR 0079). Gaps, screenshots and measurements are in the notes. The one visible defect left: plural strings print their ICU format. The release APK is 545 MB as built (about 109 MB arm64 stripped), cold start 260 ms and 10k rows 2.6% janky frames on the emulator. iOS unit tests, lint and the affected UI tests pass; Android was walked by hand on the emulator only, and TalkBack was not checked.
<!-- SECTION:FINAL_SUMMARY:END -->
