---
id: KEEP-145
title: 'Android screens, batch 2: Home (Favorites), Budgets and Overview with charts'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-28T18:55:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-135
  - KEEP-143
  - KEEP-140
type: feature
project: android
ordinal: 22000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The Home, Budget and Overview tabs work on Android against real storage, sharing views and view models with iOS.

### Scope
- **Make Favorites, Budgets and Overview build under Skip.** Their view models are Combine-free after KEEP-135.
- **Charts:** Swift Charts isn't available on Android. The 2 chart files in Overview (donut, line) get an Android implementation through `ComposeView` with a Compose chart library (choose in the plan: Vico or a small hand-drawn Canvas in Compose), fed by the same view-model data. Record the choice in an ADR or in the KEEP-113 ADR's follow-up section.
- **Home:** the Favorites grid and list layout, quick add, the month summary.
- **Budgets:** the plan editor and the category lines.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android the Home, Budget and Overview tabs show the same numbers as iOS for the same .wg fixture
- [ ] #2 Overview's donut and line charts render on Android from the shared view-model data; the chart library choice is recorded
- [ ] #3 Android light/dark screenshots match the KEEP-143 Penpot boards; iOS screenshots are unchanged, except for differences in the Overview charts that aren't noticeable, and the iOS UI suites are unchanged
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
Branch = origin/skip, task file from main. Plan approved by the user on 2026-12-28, with the shared charts on both platforms (D1).

## Decisions
- **D1 Charts: one implementation, no chart library, on both platforms.** Both charts are SwiftUI `Path`/`Shape` views in Swift, which SkipUI renders. iOS drops Swift Charts (its only two uses): the user's decision, instead of keeping two versions of each chart. Built for Android first; iOS switches in this task after a before/after comparison of every Overview state (Russian and the largest text size included), and a visible difference that can't be fixed goes to the user first. Rejected: Swift Charts on iOS next to an Android version (two implementations); Vico or a Compose Canvas behind `ComposeView` (the task's proposal: Kotlin or bridged data, and a dependency). Cost: we maintain smoothing, ticks, label placement, rounded sector corners and the selection animation. Recorded in a new ADR (next free number when merging).
- **D2 Balance card on Home: included.** iOS Home has three sections and AC #1 asks for the same numbers. Accounts builds for Android with its domain, the card and what they need; its screens stay excluded until KEEP-146 (as Transactions did for its list). A tap opens a placeholder Accounts screen until then.
- **D3 The favorite form (add, edit) is a follow-up task**, after KEEP-144 brings the keypad form and pickers it shares. It isn't in this task's scope list. Until then New Favorite opens a placeholder sheet.
- **D4 Quick add** (tap a tile) needs KEEP-144's transaction form. The tap resolves the prefill here. If KEEP-144 is in `skip` first, it opens the real form; if not, the existing placeholder sheet, and KEEP-144 gets a note to connect it.
- **D5 Views factories, not screens, are the entry points,** as on iOS. The Android routers are small ones in `android/Sources/Keep`, because AppUI doesn't build for Android (ADR 0084).
- **D6 Not here:** Material color scheme (KEEP-144), date and number formats in the device language (KEEP-201), support card on Overview (KEEP-153), TalkBack names SkipUI can't set (listed in the notes).

## SkipUI gaps found, and what we do
| Gap | Answer |
|---|---|
| `LazyVGrid` must be the only child of a `ScrollView`; Home puts it between other sections | CoreUI helper: `LazyVGrid` on iOS, plain rows on Android (Home shows at most 9 tiles) |
| No `Grid`/`GridRow` in SkipFuseUI (summary cards, Balance card) | Stand-ins in `SkipUIFallbacks.swift` on stacks |
| `symbolRenderingMode` unavailable (Trends toggle) | Helper in `View+PlatformCompat.swift` |
| `contentShape` is a no-op, so slice buttons would overlap | One tap handler on the donut; the slice comes from the tap's angle and radius (pure function, tested) |
| `draggable` and `editMode` not offered | Favorites grid: delete and edit only; reorder in the list layout (`onMove`), checked on the emulator |
| Plurals (4 in Budgets, 1 in Overview) | Overview's `categoryCount` moves to `String(localized:)`; Budgets' four already use it, checked in English and German |

## Phases (each: build, unit tests, commit)
1. **Packages build.** KEEP_ANDROID block, `skip.yml` and umbrella lines for Budgets, Overview, Favorites (without the form) and Accounts (D2); stand-ins above; what the build finds.
2. **Charts.** Pure geometry types (Y range, ticks, smoothing, sectors with gaps and rounded corners, tap-to-slice) with tests; both chart views drawn from them; iOS switched after the screenshot comparison; ADR.
3. **Wiring.** Deps and factories in `Composition/`; adapters for the category and currency use cases still missing (observe, top-level, subcategories); Accounts' real use cases replace its adapter.
4. **Screens.** Home, Budget, Overview replace the placeholders in `MainTabView`; All favorites, category drill-down, a category's transactions (the ported list with `selectedCategoryIds`), plan editor sheet with amount keypad and category picker, This month opening the Budget tab. The three `ShellStrings` go.
5. **Check and docs.** Fixture comparison, screenshots, `android/README.md`, `android/AGENTS.md`, `ios/doc/ARCHITECTURE.md`; then PR with `--base skip`, `cloud_tests` and the Android run.

Overlap: KEEP-144 and KEEP-142 are in progress and touch `MainTabView`, `Composition/`, both Android manifests and CoreUI's compatibility files. Keep those edits small and merge `origin/skip` before phase 4 and before the PR.

## Failure paths
- A read fails (transactions, plan, balances, categories, currencies): the shared view models log and track it, and the screens show what iOS shows. No new error UI.
- Saving or deleting the plan fails, including writes refused by `SyncWriteGate`: the editor's existing alert, sheet stays open.
- Tapped favorite is gone or can't be read: logged (a read failure is tracked too), no form opens. iOS shows a "couldn't open" toast; Android uses the same shared toast if it renders under SkipUI. If it doesn't, ask the user.
- No data, one point, all-zero or negative values: the chart geometry returns an empty or flat path, never NaN; Overview's empty state as on iOS.
- Task cancelled when leaving a tab: the streams end and restart in `.task`, as on iOS.

## Tests per AC
- **AC1:** load the `home`, `budget` and `overview` fixtures on the iOS simulator and copy the space file to the emulator the same day (fixture dates are relative). Favorites aren't in the space file, so the local SQLite store is copied for Home. Compare every amount and percentage on the three tabs, for the month and for one drill-down; table in the notes. Then save a plan on Android and restart. Format-only differences are KEEP-201.
- **AC2:** unit tests for Y range, ticks, smoothing, tap-to-slice and the edge cases above; existing Overview tests stay green; emulator screenshots of donut, selected slice, line chart for month and year; the ADR.
- **AC3:** Android screenshots in light and dark against the KEEP-143 boards Home, Budget, Overview (Penpot must be connected). Whatever depends on KEEP-144's color scheme is listed if it isn't merged. The Overview board has only the donut, so the line chart is compared with the iOS board; the donut's caption stays "Total" (the board says "Spent"). iOS: `HomeScreenshotTests`, `BudgetScreenshotTests`, `OverviewScreenshotTests`, `FavoritesScreenshotTests` before and after, and the Home, Budget, Overview and Favorites UI tests.
- **Builds:** `fastlane build`, `lint` and `test_package` for Budgets, Overview, Favorites, Accounts, CoreUI (`test_all` if CoreUI changes reach further); `android/scripts/build-packages.sh` and `build.sh`.
<!-- SECTION:PLAN:END -->
