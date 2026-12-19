---
name: ios-screen-screenshots
description: Capture screenshots of specific Keep screens and states (light + dark) on the simulator through Fastlane, then look at them to check the work. Use when asked for screenshots of a screen or state, when visually checking a redesign or any UI change, when comparing an implementation with its Penpot mockup, or before declaring a screen redesign task done. Covers writing `<Screen>ScreenshotTests` suites, choosing or adding data fixtures, running `fastlane screen_screenshots`, and reviewing the PNGs.
---

# Screen screenshots

Screenshots come from UI tests in `ios/KeepUITests/Screenshots/`, run by a Fastlane
lane on this worktree's own simulator. One test method = one screen state; each state is
captured in light and dark.

## Run

From `ios/`, always through Fastlane (never raw `xcodebuild`):

```bash
bundle exec fastlane screen_screenshots screen:Accounts                   # every state of a screen
bundle exec fastlane screen_screenshots screen:Accounts state:populated   # one state (test_populated)
bundle exec fastlane screen_screenshots screen:Accounts appearance:dark   # light | dark | both (default)
bundle exec fastlane screen_screenshots                                   # every *ScreenshotTests suite
```

- Output: `screenshots/<Screen>/<State> — <Light|Dark>.png` at the worktree root (git-ignored).
  The lane ends by printing the absolute path of every PNG it captured in this run.
- Simulator: `ET-<worktree folder>`, created on first use from "iPhone 17" and reused, so
  worktrees can run in parallel. It is shut down when the lane ends (also on failure), so it
  doesn't hold memory; `keep_simulator:true` leaves it booted for quick repeat runs.
  `device:<simulator name>` uses another simulator instead.
- Before the worktree is deleted: `bundle exec fastlane cleanup_worktree` deletes its simulator,
  its DerivedData folders and its build/test output (`dry_run:true` lists them first).
- Status bar is fixed at 9:41, full battery and signal.
- Appearance: the lane switches the simulator itself (`simctl ui … appearance`) and runs the
  suites once per appearance (the second run reuses the build). Don't switch appearance inside a
  test: `XCUIDevice.appearance` doesn't reliably reach the app.
- A failing test still leaves the screenshots taken before the failure; the lane prints them and
  then fails. Test logs and the `.xcresult` (with every screenshot attached) are in
  `ios/fastlane/test_output/screenshots/<Screen>/<light|dark>/`, with the app's log per test in
  `app-logs/` and its console in `app-console.log`.
- Run this lane before the functional UI tests on visual tasks: two runs of it usually find more
  problems (truncation, ordering, dark-mode contrast) than a full suite run.
- Like the other build and test lanes it waits for runs in other worktrees; see the `ios-ui-tests` skill.

## Workflow

1. **Find or create the suite.** `KeepUITests/Screenshots/<Screen>ScreenshotTests.swift`.
   The file name is the registration: the lane discovers suites by the `ScreenshotTests` suffix,
   so there is nothing to add to the Fastfile, test plan or Xcode project.
2. **One test per state**, named after the state (`test_empty`, `test_populated`,
   `test_editing`). Use the state names of the Penpot boards (`Screen / Mode — State`) so
   screenshots and mockups match by name.
3. **Get the data from a fixture**, not by tapping through forms: `launch(fixture: "demo")`.
   Use `launch()` (empty store) for empty states. Add a new fixture if `demo` doesn't fit (below).
4. **Navigate with the `BaseUITest` helpers** (`tapTab`, `openSettingsDestination`, `tapElement`,
   `revealElement`, `waitFor`, …) and wait for an element of the final state before capturing.
   Add `UITestIdentifiers` (CoreUI) to the view when something isn't reachable.
5. **Run the lane** for that screen.
6. **Look at every PNG it printed** with the Read tool. Check against the design (Penpot board
   when there is one) and look for: clipped or truncated text, misalignment, wrong spacing,
   colors or contrast that break in dark mode, wrong empty/loading state, overlapping safe
   areas or the tab bar, placeholder data.
7. **Fix and re-run** until the screenshots are right. Then report the PNG paths to the user.

## Template

```swift
import CoreUI
import XCTest

final class AccountsScreenshotTests: BaseScreenshotTest {
    func test_empty() {
        launch()
        openAccounts() // Settings › Manage › Accounts
        _ = waitFor(UITestIdentifiers.Accounts.emptyStateCTA)
        capture("Empty")
    }

    func test_populated() {
        launch(fixture: "demo")
        openAccounts() // Settings › Manage › Accounts
        // Fixture data arrives after launch-time hydration: give the first wait a longer timeout.
        _ = waitFor(UITestIdentifiers.Accounts.row(name: "Everyday Card"), timeout: 15)
        capture("Populated")
    }
}
```

`BaseScreenshotTest` API:
- `launch(fixture: String? = nil, extraArguments: [String] = [])`: clean store, English UI,
  animations off; loads the fixture after hydration.
- `capture(_ state: String)`: one PNG named for the current run's appearance, plus an
  `XCTAttachment` in the result bundle.
  Call it several times in one test only for steps of the same state (e.g. "Scrolled").
- `screenName`: folder name; defaults to the class name without `ScreenshotTests`.

## Fixtures

JSON files in `ios/Packages/Support/DevTools/Sources/DevTools/Resources/Fixtures/<name>.fixture.json`,
bundled with the app. They're loaded by `--ui-fixture <name>` at launch, or by hand from
Settings → Developer → Add Transactions → Load fixture. Loading skips ids that are already
stored, so it is safe on a store with data and repeatable.

`demo` (shared, don't change it from a redesign worktree; add your own file instead):
3 accounts ("Everyday Card" USD, "Cash" USD, "Euro Savings" EUR), about 25 default categories,
40 transactions over the last 60 days (expense, income, transfer; about half tagged with
`work`, `family`, `vacation`, `subscription`), 3 splits ("Weekly shopping" today, "Client payment"
income 20 days ago, "Lisbon day out" 30 days ago), 3 favorites.

Schema (all sections optional; amounts are decimal strings):

```json
{
  "categories": [{ "id": "groceries", "name": "Groceries", "type": "expense", "parentCategoryId": "food", "icon": "colorful-salad" }],
  "accounts": [{ "id": "acc-1", "name": "Card", "type": "bankAccount", "currencyCode": "USD", "initialBalance": "1200.00", "icon": "colorful-bank-cards" }],
  "transactions": [
    { "id": "tx-1", "type": "expense", "amount": "12.50", "accountId": "acc-1", "categoryId": "groceries",
      "description": "Supermarket", "tags": ["family"], "daysAgo": 0, "time": "18:30" },
    { "id": "tx-2", "type": "transfer", "amount": "100", "toAmount": "92", "accountId": "acc-1", "toAccountId": "acc-2", "daysAgo": 3 },
    { "id": "tx-3", "type": "expense", "accountId": "acc-1", "description": "Weekly shopping", "daysAgo": 1,
      "parts": [
        { "id": "tx-3-1", "amount": "54.20", "categoryId": "groceries" },
        { "id": "tx-3-2", "amount": "18.90", "categoryId": "pharmacy" }
      ] }
  ],
  "favorites": [{ "id": "fav-1", "type": "expense", "amount": "4.80", "accountId": "acc-1", "categoryId": "groceries", "description": "Coffee", "order": 0 }]
}
```

- `daysAgo` counts back from the day of loading (0 = today); `time` is `HH:mm` (default 12:00), and a
  time later than now is clamped to now. So "Today" sections and current-month charts always have data.
- Income: `accountId` is the account money arrives to. Transfer: `accountId` → `toAccountId`.
- Split transaction: add `parts` (income or expense, at least 2). No record is stored for the split
  itself (ADR 0067): each part is a transaction with the item's `id` as its `groupId` and the item's
  type, account, date, description and tags, plus its own `id`, `amount` and `categoryId` (`amount` on
  the item may be left out; if given it must equal the sum). Counts as one transaction in load
  summaries, like in the list.
- Recurring rules (`recurringRules`) and Siri drafts (`drafts`):

  ```json
  "recurringRules": [
    { "id": "fixture-x-rent", "shared": true, "type": "expense", "amount": "1200", "accountId": "acc-1",
      "categoryId": "rent_mortgage", "description": "Rent", "frequency": "monthly", "interval": 1,
      "startDaysAgo": 20, "endDaysAgo": -300, "generateFromDaysAgo": 0, "addAutomatically": true, "time": "09:00" }
  ],
  "drafts": [
    { "id": "fixture-x-coffee", "type": "expense", "amount": "4.50", "accountId": "acc-1", "categoryId": "restaurants",
      "spokenText": "Coffee four fifty", "isInterpreting": false, "daysAgo": 0, "time": "07:30" }
  ]
  ```

  Rule days count back from the load day (negative = future); `categoryId` is required; `accountId` left
  out is Any account and `amount` left out is Any amount (both draft rules only; an amount needs an
  account); `shared` defaults to false (private). Nothing is generated before tomorrow unless `generateFromDaysAgo` is given:
  then the loader runs the occurrence generator, which makes the rule's due days into recurring drafts
  (or transactions when automatic). Recurring drafts aren't listed in `drafts`; that section is for Siri
  drafts (`isInterpreting` shows "Interpreting…").
- `recurring`: rules (active, shared, ended, one with Any account), recurring and Siri drafts, a few
  transactions. A rule's
  scope follows Create as (draft rules private, automatic ones shared), so `shared` must equal
  `addAutomatically`; the loader rejects a rule where they differ.
- Reuse category ids from `DefaultCategories.json` (SQLiteStore) so they merge with seeded defaults.
- Use unique, prefixed ids (`fixture-<name>-…`) so fixtures don't collide.

## Rules

- Redesign worktrees only **add** files: their own `*ScreenshotTests.swift` and fixtures. Changes to
  `BaseScreenshotTest`, `ScreenshotEnvironment`, the lane or `demo` belong in a shared branch.
- Screenshot suites are not part of `ui_test_all`; functional UI tests stay in their `*UITests` suites.
- Keep each state deterministic: wait for elements, don't use sleeps; no data that depends on the
  current time beyond what `daysAgo` gives.
