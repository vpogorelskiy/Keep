---
name: ios-ui-tests
description: UI test workflow for Keep. Use when creating or editing *Screen.swift files, adding screen functionality, writing or updating UI tests, or when asked to run UI tests. Covers Fastlane-only execution, suite mapping, accessibility identifiers, and xctestplan registration.
---

# UI Tests

All UI test execution **must use Fastlane**, run from `ios/`. Never use raw `xcodebuild` or `xcodebuild test` for UI tests.

| Task | Command |
|------|---------|
| Compile the UI tests without running them | `bundle exec fastlane build_ui_tests` |
| All UI test suites (`beta` runs this first) | `bundle exec fastlane ui_test_all` |
| One suite (or several: `suite:A,B`) | `bundle exec fastlane ui_test_suite suite:<SuiteName>` |
| Only some tests of one suite | `bundle exec fastlane ui_test_suite suite:<SuiteName> test:<testA>[,<testB>]` |

Results: `fastlane/test_output/ui/` (`ui/<SuiteName>/` for a suite, `ui/<SuiteName>/<tests>/` for
single tests). Each result folder has:

| Path | What's in it |
|---|---|
| `app-logs/<Suite>/<test>.log` | The app's own `Logger` output for that test, timestamped. Failed tests also carry it as an attachment in the `.xcresult` |
| `app-console.log` | The simulator's unified log for the app process: system frameworks too (SQLite, crashes) |
| `build-logs/` | xcodebuild output |
| `*.xcresult`, `report.junit` | Results, failure screenshots, element hierarchies |

## What a task runs

A task compiles the whole UI test target with `build_ui_tests`, then runs **only the tests of the feature
it edited** (ADR 0063), normally with `ui_test_suite … test:…`. Use the mapping table below to find the
feature suite. Changing `BaseUITest`, fixtures, `UITestIdentifiers` or other shared UI-test code does not
widen the selection: compile everything, run only this feature's tests, and let the nightly full run catch
regressions elsewhere.

Ask the user before running another suite, a whole suite, several suites or `ui_test_all`. The nightly
full run and `fastlane beta` are the broader safety nets. An explicitly requested local fallback
(`affected_tests run:true` or `cloud_tests` when Xcode Cloud is unavailable) may run the affected unit
tests and one identified edited-feature suite; if no single suite can be identified or several are
needed, it fails before UI tests and tells the agent to ask.

## Running: time and cost

- A suite takes up to 10 minutes, the full run about 45. Run lanes in the background with a long timeout
  (Claude Code: Bash `run_in_background` with `timeout: 7200000`); the default 30-minute limit kills them
  halfway.
- Build and test lanes queue across worktrees (one at a time by default). For more at once, set
  `export ET_XCODE_SLOTS=<n>` machine-wide in `~/.zshenv`, not per command: every process must use the
  same value, or a lane expecting to run alone can end up next to another.
  "Waiting for other xcodebuild runs…" names the worktree and lane holding the slot; that wait is
  normal, not a hang. `lock:false` skips the queue for one run.
- Visual work: run the screenshot lane (`ios-screen-screenshots`) **before** the UI tests. It is
  cheaper and finds more layout problems per minute.
- After a failure, re-run **only the failing tests** with `test:` while you fix them.

## When a test fails

1. Read the failure message in the lane output (scan prints failed tests and assertions).
2. Read `app-logs/<Suite>/<test>.log` and grep `app-console.log` around the failure time. A test
   failure says *what* is wrong on screen; the logs usually say *why* (an error while saving, a
   reload that returned nothing, a crash).
3. If the logs don't explain it, add `Logger.shared.debug(…)` at the suspect spots in the app (state
   changes, repository results), re-run the single test, read the log again. Remove or downgrade
   noisy lines afterwards.
4. Decide whether the app or the test is wrong. Flaky "sometimes" failures are usually app races;
   don't hide them with retries or longer sleeps.
5. Never make a test pass by working around the accessibility tree (tapping coordinates instead of an
   element, accepting a merged element). If VoiceOver can't reach a control, that is an app bug: fix
   the view, or report it to the user as an open problem.

Failures that are not about the app (runner killed before connecting, `-showBuildSettings` timeout,
simulator boot failure) are infrastructure: re-run once; if it repeats, say so instead of
changing tests.

---

## What belongs in a UI test (ADR 0031)

- **Precondition data comes from fixtures.** Don't create accounts, categories, transactions or favorites
  through the UI to set a test up. Override `launchFixture` (and `extraLaunchArguments` for launch state such
  as `-dev.mock.tipOutcome failed`) in the suite; a suite with mixed needs decides by `testMethodName`. Both apply
  to the test's one launch. Use `app.terminate()` only to check behavior across a relaunch.
- **`ui-base`** (two accounts, categories, one favorite), **`ui-transactions`** (today's transactions) and
  **`ui-recurring`** (`ui-base` plus one monthly rule and its draft for today) are for functional tests; their names are in `UITestFixtureData`. Don't change `demo`, `favorites` or `overview`
  for a functional test: screenshot tests depend on them. `BaseUITest` waits for a `ui-*` fixture before the
  test starts; with another fixture, wait for one of its rows yourself (timeout 15 s).
- **Logic is tested in ViewModel or use case unit tests:** validation, filtering, calculations, what a form
  loads. A UI test checks what only the running app can show: navigation, wiring, gestures, accessibility,
  state across launches.
- **Each creation flow keeps one test through the real form:** `testAddAccountViaAddAccountRow`,
  `testAddCategoryHappyPath`, `testAddTransactionViaAddTab`, `testAddFavoriteFromNewFavoriteTile`.

---

## Screen → UI test suite mapping

When a screen changes, this table shows which suite holds that feature's UI tests.

| Screen file(s) | Fastlane suite |
|----------------|----------------|
| `MainTabView.swift`, `SettingsSheet.swift`, `TabNavigationScreen.swift` | `AppLaunchUITests` |
| `AccountsScreen.swift`, `AddAccountScreen.swift` | `AccountsUITests` |
| `TransactionsScreen.swift` | `TransactionsUITests` |
| `AddTransactionSheet.swift` and its views (`TransactionAmountCard`, `TransferCards`, `TransactionFormRows`) | `AddTransactionUITests` |
| `Views/Split/*` (split mode of the Add Transaction sheet), `AddTabHitArea.swift` | `SplitTransactionUITests` (+ `AddTransactionUITests` when the sheet's single mode changes) |
| `FavoritesScreen.swift` | `FavoritesUITests` |
| `AddFavoriteScreen.swift` | `FavoriteFormUITests` |
| `OverviewScreen.swift` | `OverviewUITests` |
| `CategoriesScreen.swift`, `AddCategoryScreen.swift` | `CategoriesUITests` |
| `CurrenciesScreen.swift`, `CurrencyDetailsScreen.swift` | `CurrenciesUITests` |
| `SettingsScreen.swift`, `SharingScreen.swift` | `SettingsUITests` |
| `IntroGuideScreen.swift`, `AnalyticsConsentScreen.swift` (IntroGuide package; the first-launch intro) | `IntroGuideUITests` |
| `TagsListScreen.swift`, `TagsPickerSheet.swift`, `TagRows.swift` | `TagsUITests` |
| `AboutScreen.swift`, `OpenSourceLibrariesScreen.swift`, `LicenseTextScreen.swift` | `AboutUITests` (+ `IntroGuideUITests` for Support › Share usage statistics) |
| `ExportTransactionsScreen.swift`, `Import*Screen.swift` | `ExportImportUITests` |
| `RecurringRulesScreen.swift`, `RecurringRuleFormView.swift` (Recurring package) | `RecurringUITests` |
| `RepeatSheet.swift`, `RepeatSettingsSection.swift` (Recurring package; Repeat on the transaction form) | `AddTransactionUITests` (+ `RecurringUITests`, which shares the section) |
| `Keep/Siri/`, `Keep/ApplePay/` (App Intents), `Container+StorageRegistration.swift` | `AppIntentsUITests` |
| `AmountKeypadSheet.swift` (CoreUI: Split's amount sheets, the Recurring form's Amount) | `SplitTransactionUITests`, `RecurringUITests` |

If a change spans multiple screens (e.g. shared navigation), check each of their suites.

---

## When editing an existing screen

1. Identify suite(s) from the table above.
2. **Update UI tests** when the change adds, removes, or changes user-visible behavior:
   - New button, row, tab, sheet, or form field → add test + `UITestIdentifiers` on the view
   - Changed navigation path → update navigation steps in the suite
   - Changed labels/empty states → update assertions
3. Compile the UI tests and run this feature's tests before marking the task complete:
   ```bash
   bundle exec fastlane build_ui_tests
   bundle exec fastlane ui_test_suite suite:AccountsUITests test:testAddAccountViaAddAccountRow,testEditModeTapOpensEditForm
   ```
4. Fix failing tests in the same change — do not leave broken UI tests.

---

## When creating a new screen

Before the task is complete:

1. Create `KeepUITests/<FeatureName>UITests.swift` extending `BaseUITest`.
2. Add identifiers in `CoreUI` → `UITestIdentifiers.swift` (never hardcode strings in tests).
3. Register the class in `KeepTests/UITests.xctestplan` and `KeepTests/CI.xctestplan` →
   `selectedTests` (the Fastfile reads its suite list from `UITests.xctestplan`).
4. Map it to the packages it covers in `ios/scripts/ui_test_map.json`, so PR runs in Xcode Cloud pick it when
   those packages change (ADR 0054). `test_all` fails while a suite is missing from either.
5. Run the tests you added:
   ```bash
   bundle exec fastlane ui_test_suite suite:<FeatureName>UITests test:<testFeatureNameScreenOpens>[,<testOther>]
   ```
   Ask before running the whole new suite.

### Minimum coverage per new screen

- Navigation to the screen (tab, FAB, gear → Settings sheet, or row tap)
- Each major interactable element (tap, save, cancel)
- Edit mode: fields pre-filled when opened for edit
- Empty or error state when applicable

### Template

```swift
import CoreUI
import XCTest

final class FeatureNameUITests: BaseUITest {
    func testFeatureNameScreenOpens() {
        // navigate + assert UITestIdentifiers
    }
}
```

Reference: `KeepUITests/AccountsUITests.swift`, `BaseUITest.swift`.

---

## Accessibility identifiers

```swift
// ✅ GOOD
.accessibilityIdentifier(UITestIdentifiers.Accounts.editButton)

// ❌ BAD
.accessibilityIdentifier("editButton")
```

Add constants under the feature namespace in `UITestIdentifiers.swift`.

---

## Screenshots

Screenshot suites (`KeepUITests/Screenshots/*ScreenshotTests.swift`) are separate from these
functional suites and run with `bundle exec fastlane screen_screenshots`. See
the `ios-screen-screenshots` skill.

---

## Checklist (agent)

- [ ] Screen change mapped to suite(s)
- [ ] UI tests created or updated for new/changed behavior
- [ ] `UITestIdentifiers` added for new interactables
- [ ] New suite registered in `UITests.xctestplan`, `CI.xctestplan` and `ios/scripts/ui_test_map.json`
- [ ] Screenshots checked first for visual changes
- [ ] `bundle exec fastlane build_ui_tests` green
- [ ] Edited feature's tests run with `bundle exec fastlane ui_test_suite suite:... test:...` and passing
- [ ] Anything broader was asked about first (ADR 0063)
