---
id: KEEP-050
title: Overview refinement
status: To Do
assignee: []
created_date: '2026-11-07T15:44:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - design
  - tech-debt
milestone: m-5
dependencies:
  - KEEP-009
references:
  - 'PR #27 (private history)'
priority: low
type: enhancement
project: ios
ordinal: 47000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-009 (B08 Overview, PR #27). The multi-agent review of PR #27 (`/review-pr-swift`, 2026-11-05) found 13 Important issues; all but one were fixed in the PR (commit 20761ae4). This task collects the **skipped Important finding** and the **28 Advisory findings**, plus a flaky UI-test helper seen while verifying the PR. None is a release blocker; group them into one or a few small PRs.

Paths are relative to `ios/Packages/` unless noted.

## Skipped (Important, deferred by decision)

**S1. Missing exchange rate / unknown account silently count as the default currency.** `Features/Overview/Sources/Overview/Domain/CurrencyConverter.swift` (`toDefault(_:accountId:)`, `toDefault(_:currencyCode:)`). A currency without a rate converts 1:1 (`Constants.fallbackRate`), a rate ≤ 0 returns the raw amount, and an account id that isn't found counts as default currency — all without a log or UI signal. Before the PR this only affected the donut; now it also feeds the Income/Expense/Cash flow/Balance lines and today's total balance, which the Balance line walks back from. **Decision (2026-11-05): keep 1:1 for now; revisit with the Currencies redesign.** At minimum add a warning log per currency code / account id; ideally exclude the affected amounts and show "rate unavailable".

## Advisory — code

- **A1. Unused string.** `Strings.Overview.other` (`overview.other`, 20 translations) has no call site. Remove it, or use it in the donut's accessibility text for the Other slice.
- **A2. Fixed font sizes bypass the design tokens / Dynamic Type.** `OverviewScreen.swift`: empty-state icon `.font(.system(size: Constants.emptyIconSize))` and the chart-mode button `.font(.body.weight(.semibold))`; `TrendsLineChart.swift` `TrendRow.toggleIcon` `.font(.title2)`. Use `AppFonts.*` or text-style based sizes.
- **A3. Concatenated accessibility label.** `CategoryDonutChart.swift` uses `"\(caption) \(totalText)"`. Use `accessibilityLabel(caption)` + `accessibilityValue(totalText)` (or a localized format).
- **A4. Week title ignores the app's date-format setting.** `OverviewViewModel.dateSwitcherViewModel` passes `day:`/`month:` from `AppDateFormatter` but `week:` stays `DatePeriodFormatter.weekRange` (system locale). Add a week formatter to `AppDateFormatter` and pass it.
- **A5. One-second gaps at bucket/period boundaries.** `TrendsData.series` and `SelectedPeriod.dateRange` use inclusive ends of `next start − 1s`; a transaction at 23:59:59.5 falls in no daily bucket, and a month built from daily buckets can differ from the period total. Switch to half-open `[start, nextStart)` intervals.
- **A6. "Show all transactions" can open an empty list.** `OverviewViewModel.parentSubtreeCategoryIds` stays empty when the parent category isn't found (e.g. deleted while its drill-down is open), and an empty set becomes `.categoryIdIn([])`, which matches nothing. Hide the card when the set is empty, or make the id set non-empty by type.
- **A7. "No subcategory" row shares the parent's id.** `CategorySpending.id`, `Row.id` and `Slice.Kind.category(id:)` use `category.id`; the parent-own row is only told apart by `isParentOwn`. Give it its own identity (e.g. `"<id>#own"`) or replace the Bool with `enum Source { case category, parentOwn }`.
- **A8. `CategoryBreakdown.init(spendings:)` doesn't enforce its preconditions.** It expects one sign and descending magnitude (the VM guarantees it); mixed signs make `total` disagree with the percentages. `maxSlices == 0` traps in `prefix(-1)`. Add `precondition(maxSlices >= 1)` and sort/filter inside, or store `total` as a magnitude plus the type.
- **A9. Drill-down state lives beside the breakdown.** `drillDownCategoryIds` and `parentSubtreeCategoryIds` are separate `@Published` sets (now set together from `LoadedBreakdown`). Move "drills down" into `CategoryBreakdown.Row` and the subtree ids into `CategoryBreakdown`.
- **A10. `TrendsData.summaries` is an array documented as "one per line in allCases order".** Duplicates or missing lines are representable; the screen falls back to `?? 0`. Store `[TrendLine: Summary]` or a four-field struct.
- **A11. `MoneyFlow` invariants are only in comments** ("expense is a positive magnitude"). Use `enum Kind { case income(Decimal), expense(Decimal) }` or assert non-negative values.
- **A12. `SelectedPeriod.week(Date)` / `.day(Date)` aren't normalized.** Equality compares the raw date, so two values for the same week can differ (defeats `selectedPeriod != newPeriod`, NavigationPath payloads). Normalize to the week start / start of day in a factory or in `==`/`hash`.
- **A13. `TransactionsDestination.list.id` omits the period and title** (`AppUI/.../AppDestinations.swift`). Harmless for pushes; would collide as a `.sheet(item:)`. Include the period or document why not.
- **A14. `CategoryAmountTree` recurses without cycle protection.** A cyclic `parentCategoryId` graph (e.g. concurrent sync edits) would recurse forever in `subtreeAmount`/`subtreeIds`. Track a visited set; drop the dead `?? ""` in the init.

## Advisory — tests

- **U1. Fixed sleeps in `OverviewViewModelTests`.** Many tests wait with `Task.sleep(nanoseconds: 500_000_000)` and use `Date()` instead of the injectable `now:`. Move to `waitUntil { … }` from `TestSupport` (`.claude/rules/ios/unit-tests.md`) and fixed dates.
- **U2. Two old UI tests can pass without asserting.** `OverviewUITests.testCategoryRowDrillDown` and `testCategoryRowNavigatesToFilteredTransactions` wrap their checks in `if element(...).waitForExistence(...)`. Assert the row exists, or replace them with fixture-based tests (`overview` fixture).
- **U3. `CategoryBreakdownTests` gaps:** zero total (all percents 0), a custom `maxSlices`, and `share`/`percent` of rows grouped into Other.
- **U4. `DateSwitcherViewModelTests` gaps:** `SelectedPeriod.containing(_:kind:)` for `.week` and `.day`, `shifted(by:)` for `.week` across a year boundary, `.day` shifting.
- **U5. No test for `TransactionsDestination.list` id** (`categoryIds.sorted().joined(",")`): same set → same id, different sets → different ids.
- **U6. Locale-dependent UI tests.** `OverviewUITests.testPeriodMenuSwitchesToWeek` and `OverviewScreenshotTests.test_lineChartYear` find the menu items by English labels ("Week", "Year") and check for an en dash. Give the menu items accessibility identifiers.
- **U7. `overview.fixture.json` times (09:00–09:25, `daysAgo: 0`) are future-dated when the suite runs early in the morning.** Harmless today; use earlier times or `daysAgo: 1` if Overview ever filters by `now`.
- **U8. Flaky shared helper `BaseUITest.tapTab`.** In three Overview suite runs a different test failed because the tab tap right after launch didn't register (app stayed on Favorites; hierarchy showed `tabBar.favorites` Selected). Retry the tap until the tab button is selected (or wait for the tab root), so every suite benefits.

## Advisory — comments and docs

- **C1.** `TrendsLineChart.yDomain` doc says the highest line "sits below the top gridline"; with `niceCeiling` it can sit exactly on the top. Say "at or below the top of the axis".
- **C2.** `DateSwitcherViewModel.selectPeriodType` doc says it resets to "the current date/month/year"; add week.
- **C3.** `CategoryDonutChart.Constants.angularInset` comment ("Half of the 4pt gap on each side of a slice") is hard to parse: "2pt inset per side, so adjacent slices have a 4pt gap".
- **C4.** `CategoryBreakdown.Row.percent` doc claims percentages always add up to 100; only when the total is non-zero.
- **C5.** KEEP-009's "Open questions" are still listed although they were postponed to the Ideas in `ios/doc/Release todos.md`; mark them postponed.
- **C6.** The ADR index row for the Overview trends decision has no date in the title column, unlike the other rows (`ios/doc/decisions/README.md`).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 S1 is either resolved with the Currencies redesign task (linked here) or at least logs a warning for a missing/invalid rate and an unknown account
- [ ] #2 Code advisories A1–A14 are fixed or explicitly declined with a note in this task
- [ ] #3 Test advisories U1–U7 are fixed or declined with a note; Overview package tests no longer use fixed Task.sleep waits
- [ ] #4 BaseUITest.tapTab retries until the tab is selected and the Overview UI suite passes in two consecutive runs
- [ ] #5 Comment and doc advisories C1–C6 are fixed
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
