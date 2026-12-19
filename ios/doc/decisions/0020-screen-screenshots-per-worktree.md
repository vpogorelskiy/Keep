# 0020. Screen screenshots: per-worktree simulator, appearance switched by the lane, app-side fixtures (2026-11-04)

Status: Accepted

**Decision:** Screenshots of screens/states come from UI tests (`<Screen>ScreenshotTests`, one test per state) run by the `screen_screenshots` lane. Each worktree uses its own simulator (`ET-<worktree folder>`). The lane sets the appearance with `xcrun simctl ui <udid> appearance` and runs the suites once per appearance (the second run uses `test_without_building`). Test data comes from JSON fixtures bundled in AppUI, loaded through the repositories by `FixtureLoader` after the first hydration; the same loader backs the developer "Add Transactions" screen. Suites are discovered from file names, so a worktree adds a screen without editing shared files.

**Why:** Redesign worktrees run in parallel and need fast, repeatable screenshots of rich states (charts, long lists) for the user and for agent self-checks.

**Rejected alternatives:**
- `XCUIDevice.shared.appearance` inside the test: it didn't reach the app (dark captures came out light).
- Creating data by tapping through forms: too slow and fragile for populated states.
- fastlane `snapshot`: tied to App Store device/language matrices; one simulator per device, no per-worktree isolation.
- A shared simulator: parallel worktrees would fight over it.

**Consequence:** Fixture loading skips ids that are already stored (repeatable, safe on real data); fixture ids must be unique (`fixture-<name>-…`). Screens that force their own color scheme (the design system gallery) can't be captured in both appearances. Screens with unsorted data (Accounts) aren't fully deterministic until the app sorts them.
