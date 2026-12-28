---
id: KEEP-144
title: 'Android screens, batch 1: Transactions list and Add Transaction'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-28T21:42:00Z'
labels:
  - android
  - skip
  - transactions
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-134
  - KEEP-143
  - KEEP-140
references:
  - https://github.com/vpogorelskiy/Keep/pull/29
type: feature
project: android
ordinal: 21000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The Transactions tab and the Add Transaction flow work on Android against real storage. They share the SwiftUI views and view models with iOS and use `#if os(Android)` only where SkipUI has gaps.

### Scope
- **Make Transactions build under Skip** (skip.yml, plugin). Its view models are Combine-free after KEEP-134.
- **Transactions list:** day sections, the summary bar, search (`.searchable` is partial), drafts. Swipe actions are replaced by the pattern KEEP-143 decided. Paging works if KEEP-093/KEEP-112 have landed.
- **Add Transaction:** amount keypad, category, account and tag pickers, date, note, split. Multi-detent sheets become what KEEP-143 decided, and the keyboard safe area is handled explicitly.
- **Accessibility identifiers** stay the same, so they become Compose test tags for KEEP-151.
- **Gaps:** keep `#if os(Android)` blocks small. If the same workaround is needed in several places, it goes into a CoreUI modifier.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 On Android the user can browse, search and open transactions and add, edit, split and delete one; the data is in the .wg file afterwards
- [x] #2 Android light/dark screenshots of the list and the form match the KEEP-143 Penpot boards
- [x] #3 iOS behavior and screenshots of these screens are unchanged; the iOS UI suites pass
- [x] #4 Workarounds for SkipUI gaps live in shared CoreUI modifiers where they repeat; the notes list them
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
Branch = origin/skip (fast-forward checked), PR into skip. Approved by the user on 2026-12-28.

## Research findings
- The list already runs on Android (KEEP-132, KEEP-140), but its actions go nowhere: no router handles edit, copy, draft or favorite. The form (`UI/Add`, the views factory) is excluded from the Android build.
- The form needs pickers from packages that don't build for Android: Categories, Accounts, Tags. The category list is UIKit on iOS and `EmptyView` with `TODO(KEEP-146)` elsewhere.
- CoreUI parts the form needs are behind `#if !os(Android)`: BaseNavigationScreen, OverlayContent, ToastView/ToastPresenter, KeypadView, AmountKeypadSheet.
- SkipUI 1.69.2 / skip-fuse-ui 1.21.0 (sources read):
  - `presentationDetents` takes `detents.first` of a Set, so `[.medium, .large]` gives either one; the sheet always skips the partially expanded state.
  - `swipeActions`, `contextMenu`, `safeAreaInset`, `ViewThatFits` exist. `Layout`, `Grid`/`GridRow` weren't found; `listSectionSpacing`, `presentationCornerRadius` and `presentationDetents(selection:)` are unavailable.
  - The keyboard isn't a safe area: the content shrinks above it.
  - `material3ColorScheme` exists in SkipUI only (Kotlin side), not in SkipFuseUI.
  - No date range picker.
- A deleted transaction's id is tombstoned in the document, which refuses writes to it (see `SaveTransactionWithRepeatUseCaseImpl`), so Undo can't write the old id back.

## Decisions
- **D1 Pickers from the real packages.** Tags, Accounts and Categories get the Android block now, limited to what the pickers need. KEEP-146 adds their management screens. In the pickers "Add account" / "Add category" and the account row's swipes are hidden on Android until KEEP-146 (the forms need IconPicker and Currencies). Categories gets an Android `CategoriesListView` for selection, collapse and search; reorder and delete stay in KEEP-146. Rejected: throwaway pickers in `android/`.
- **D2 Repeat (↻) is hidden on Android** until KEEP-146/KEEP-150: nothing there runs recurring rules yet, so a rule made there would add nothing on that device. The Apple Pay questions never show (no wallet cards); the review prompt does nothing until KEEP-153.
- **D3 Favorites:** the star button and Favorite Picker of the form work (a board exists). Favorites builds its domain part for Android. The row's "Favorite" action opens the favorite form, which is KEEP-145, so swipe and menu leave it out until then.
- **D4 Delete with Undo, Android only** (`design/android.md`): delete at once, snackbar with Undo. Undo saves the transaction again under a new id, a split under a new groupId with all its parts. Drafts get no Undo: skipping a recurring draft also writes the skipped day. iOS keeps deleting without Undo. Rejected: delaying the delete until the snackbar goes, because it is lost when the app is killed.
- **D5 One detent per sheet on Android.** Partially expanded → expanded isn't possible with SkipUI. Add Transaction, date and category sheets: large; Favorite Picker and Tags: medium; keypad sheets: their content height. `design/android.md` records the deviation.
- **D6 Navigation** lives in `android/Sources/Keep/Presentation` (ADR 0084): the tab view builds the form result once, when the action arrives, and keeps it in its sheet item. No new `*FormHost` view (KEEP-198 removes those).
- **D7 Out of scope:** date and number language (KEEP-201), long press on + (KEEP-147), paging (KEEP-093 and KEEP-112 are To Do).

## Phases (build, unit tests and commit after each)
1. **Theme and CoreUI.** Both Material ColorSchemes from the token table in `design/android.md`, set in Kotlin (`Main.kt`), with a check against `design/tokens.json`; navigation bar 64 dp with the + aligned; SkipUI's text styles compared with the type table. Make the guarded CoreUI parts build: keypad without `Grid`, base screen, overlay, toast as a snackbar with an optional action. New helpers in `CoreUI/Compatibility`: single detent, section spacing, corner radius, keyboard-following field.
2. **List.** Long-press menu with the same actions as the swipes, from one shared action list; delete with Undo (D4); search bar at the top with back and clear (as on the board); Material date range picker for the custom period through `ComposeView`, starting on the app's first weekday; a detent on that sheet.
3. **Picker packages.** Android blocks for Tags, Accounts, Categories, Favorites (domain) and AppReview: manifests, `skip.yml`, `SharedPackages`; the Android category list. Their use cases replace the adapters in `FeatureAdapters.swift`. Plural accessors of these packages move to `String(localized:)` (KEEP-140 note).
4. **Form.** Remove the `exclude`; replace `FitTolerance` (`Layout`) and the UIKit keyboard code of `NoteInputOverlay` on Android; plain form, transfer, date, tags, note, favorites, split and its sheets. Factory deps and routing in the app: +, tap to edit, split, draft, copy. The placeholder sheet and its sample button go.
5. **Check and docs.** Emulator run of every flow, light and dark screenshots compared with the Penpot boards, app restart and rebuild from the space file; identifiers checked in the Compose tree; `design/android.md`, `android/README.md`, `android/AGENTS.md`, Transactions README, ADR 0084 update; list of workarounds in the notes.
Then finish the task, open the PR with `--base skip`, run the iOS tests and wait for the Android CI run.

## Failure paths
- Save fails: the form's error alert, as on iOS; the form stays open with its input. Logged and tracked by the existing view models.
- The transaction to edit can't be loaded (deleted meanwhile): toast "Couldn't open…", the form closes, as on iOS; on Android the toast is the snackbar.
- Delete fails: logged and tracked by `TransactionsViewModel`, the row comes back on reload; no Undo is offered.
- Undo fails: logged, `trackError`, and a snackbar with the store's error text. The transaction stays deleted.
- Pickers can't load accounts, categories or tags: the packages' own error states with Retry, or their alert.
- Saving the favorite fails after the transaction was saved: the existing toast.
- Writes refused by `SyncWriteGate` (space file not open): the same save alert; Android still has no recovery screen (KEEP-140 gap).
- The date range picker returns no end day: OK stays disabled.
- Closing a sheet cancels its `.task`s; a save already started finishes.

## Tests per AC
- **AC1:** unit tests for Undo (plain, split, failure, new ids), the shared row action list (saved, draft, recurring draft), the hidden Repeat and the hidden Add rows; existing Transactions, Tags, Accounts, Categories and Favorites tests. On the emulator: add, edit, split, search and delete, then delete the SQLite files and restart, so what shows comes from the space file (`keep.keep`; the AC's ".wg" is the old name).
- **AC2:** light and dark emulator screenshots against the boards: Transactions (default, Search Results, Long-press Menu, Custom Period, Deleted/Undo), Add Transaction, Favorite Picker. Differences from D2, D3 and D5 are listed in the notes.
- **AC3:** `fastlane build`, `test_package` for the changed packages and those importing changed API, `screen_screenshots` of the list and the form before and after, `lint`, and the UI suites `TransactionsUITests`, `AddTransactionUITests`, `SplitTransactionUITests`. Pickers are covered by those; other suites only if asked (ADR 0063).
- **AC4:** `grep 'os(Android)'` over the changed features, repeated workarounds moved to CoreUI, list in the notes.
- `android/scripts/build-packages.sh` and `build.sh` after the phases that change shared code; the PR's Android run.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Also: a Material date range picker replaces the custom-period popover (KEEP-132 gap); the app calendar's first weekday must reach it; set a detent on the sheet.

2026-12-28: plan approved by the user with D1 to D5, and running the iOS UI suites TransactionsUITests, AddTransactionUITests and SplitTransactionUITests.

2026-12-28, implementation notes.

**Deviations from the plan**
- Undo restores a split's parts under new ids but keeps their `groupId` (the plan said a new one): only the parts' ids are tombstoned.
- Tags and Favorite Picker open expanded, not at half height (D5, and unlike the Favorite Picker board): the keyboard hides the results at half height and SkipUI can't grow a sheet.
- The type mapping needed a correction in `Main.kt` (`keepTypography`); dialog titles are 26 instead of 24 because they share a role with `.title2`.
- Phases 2 and 4 are one commit: they change the same files.

**Workarounds for SkipUI (AC4)**, all in CoreUI unless a file is named
- `View+PlatformCompat.swift`: `sheetDetents` (one height), `sheetBackground`/`sheetEdgeBackground` + `MaterialSheetSurface` (navigation stacks painted with the screen color), `sheetCornerRadius`, `sectionSpacing`, `cardListStyle`, `rowSeparators`, `rowSeparatorTint`, `minListRowHeight`, `pinnedSearchField`, `plainTextField`, `screenSearchBar` (over the list, which keeps the hidden bar's 64 dp free), `toolbarChip`, `onSystemBack` + `SystemBackModifier`, `longPressMenu`, `environmentCalendar`, `strokeInside`, `withoutAnimation`.
- `SkipUIFallbacks.swift`: `ContentUnavailableView` with description and actions, `layoutPriority`.
- `CustomPeriodDatePicker`, `GraphicalDayPicker`: Material's pickers through `ComposeView`, so weeks start on the app's first weekday.
- Used once, so local: `FittingForm` (Transactions; no `Layout`, `ViewThatFits` crashes over a list), `NoteInputOverlay` (Done submits), `TransactionsScreenChrome` (title style), `CategoriesListView+Android` (the iOS list is UIKit), `TagRows`.
- `@Observable` files import SkipFuse or SwiftUI, else views don't redraw; `check_module_graph.py` now checks it.

**Checked on the emulator:** add (expense, income on another day, transfer), edit, note, tags, favorite, split create/edit, search, custom period, swipes, long-press menu, delete and Undo (plain, split). Then the SQLite files were moved away and the app restarted: the list came back complete from `keep.keep`.

**Boards (AC2):** list, search, menu, Undo, custom period and form compared in light or dark with the Penpot exports. Corrected on the way: title size, order of search and gear, tab icon colors, gap under the search bar, snackbar corners, date chip. Back now closes search instead of leaving the app.

**iOS (AC3):** 40 screenshots of the list, the form and split compared pixel by pixel with the base commit: 38 identical, one differs by the blinking cursor, one by 0.05% at the Save button's edge (its dark version is identical). UI suites Transactions, AddTransaction and SplitTransaction pass; they ran before the last Android-only corrections in CoreUI.

**Differences from the KEEP-143 boards that stay:** the long-press menu opens at the row's left edge with icons after the text (SkipUI), no Repeat in the form (D2), no Favorite in the menu (D3), Favorite Picker height (above), Custom Period is a sheet with Cancel/OK instead of a full screen with X/Save, dates in English whatever the language (KEEP-201), the swipe's Delete is SkipUI's own red.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
The Transactions list and the Add Transaction form work on Android against the real storage, sharing the SwiftUI views and view models with iOS.

**What changed**
- Android app: + opens the form, a tap edits, long press or swipe offers Copy and Delete, delete offers Undo; search and the custom period picker are Material's. Material color schemes are generated from the design tokens (`material_theme.py`, checked by lint).
- Accounts, Categories, Tags, Favorites and AppReview build for Android as far as the form needs them.
- SkipUI workarounds are CoreUI helpers in `Compatibility/`; the notes list them. Lint now fails on an `@Observable` file in an Android package without the SkipFuse or SwiftUI import, because its views don't redraw.
- iOS behaves as before.

**Verified:** iOS build, unit tests of ten packages, lint, three UI suites, 40 before/after screenshots; Android app and shared packages build, every flow on the emulator in light and dark, and the list rebuilt from `keep.keep` after its SQLite files were removed.

**Not on Android yet:** Repeat, Add account/category in the pickers (KEEP-146), the row's Favorite action (KEEP-145), localized dates (KEEP-201), hold + for voice (KEEP-147).
<!-- SECTION:FINAL_SUMMARY:END -->
