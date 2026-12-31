# iOS app

SwiftUI app (iOS 17+), local SPM packages in `Packages/` (only iOS ships them) and `../shared/` (both apps), Clean Architecture + MVVM, Factory DI,
SQLite (GRDB) + Automerge storage. How it fits together: `doc/ARCHITECTURE.md`. Repo-wide rules: `../AGENTS.md`.

## Commands

Run from `ios/`, always through Fastlane. Never call `xcodebuild` directly or `cd` into a package.

| Task | Command |
|------|---------|
| Build the app | `bundle exec fastlane build` |
| Compile the UI tests too, without running them | `bundle exec fastlane build_ui_tests` |
| Unit tests of the affected packages, one run | `bundle exec fastlane test_package packages:<DirA>,<DirB>` (or `package:<DirName>`; `configuration:Release` for benchmarks) |
| All unit tests: app + every package, one build (`UnitTests.xctestplan`) | `bundle exec fastlane test_all` (unit lanes run test classes in parallel: CPU cores − 2 workers; `test_workers:<n>` or env `ET_TEST_WORKERS`, `1` = serial; ADR 0056) |
| One UI test suite | `bundle exec fastlane ui_test_suite suite:<SuiteName>` — ask first (ADR 0063) |
| Re-run single UI tests | `bundle exec fastlane ui_test_suite suite:<SuiteName> test:<testA>[,<testB>]` — the task default |
| All UI tests | `bundle exec fastlane ui_test_all` — nightly/beta, or ask first |
| Tests the branch affects (the selection Xcode Cloud runs) | `bundle exec fastlane affected_tests` (`run:true`: affected unit tests plus one edited-feature UI suite; ask before more) |
| Affected tests in Xcode Cloud, after pushing | `bundle exec fastlane cloud_tests` (local fallback has the same narrow UI rule; `local:true` or env `ET_CLOUD_TESTS=off` forces local; PRs into `release/*` always run locally; ADR 0054, 0068) |
| Xcode Cloud runs of all worktrees: queued, running, recent | `bundle exec fastlane cloud_status` (`active:true` only queued and running; `limit:<n>`) |
| Lint Swift changed since the branch's base (the PR's, else the task's; `base:<ref>`) with layout rules + SwiftLint, the module graph, raw colors (`scripts/check_raw_colors.py`, also in Xcode Cloud) and that `Glyphs.xcassets` matches `design/icons` (`scripts/check_glyph_catalog.py`) | `bundle exec fastlane lint` |
| Check category icon data (also run by `test_all` and Icons/SQLiteStore tests) | `bundle exec fastlane validate_icons` |
| Screenshots of a screen (light + dark) | `bundle exec fastlane screen_screenshots screen:<Screen> [state:<state>]` |
| App Store screenshots for the listing, from the Penpot boards (never uploads; ADR 0065) | `ios-store-screenshots-penpot` skill: `scripts/store_screenshots/mockup_texts.py` → rows built and exported in Penpot → `penpot/finalize_export.swift` → `fastlane/screenshots/<locale>/` |
| App Store screenshots from the simulator, to check the app against the store set (never uploads; ADR 0064) | `bundle exec fastlane store_screenshots [languages:en-US,de-DE] [capture:false]` → `fastlane/screenshots/<locale>/` (replaces that folder's PNGs); `ios-store-screenshots-simulator` skill. Captions and fixture texts: `scripts/store_screenshots/languages.json` |
| Clean up before deleting a worktree | `bundle exec fastlane cleanup_worktree [dry_run:true]` |
| Nightly TestFlight (launchd on the dev Mac, from `skip` until KEEP-141, only when `ios/` or `shared/` changed since the last `nightly/*` tag) | Set up and run by the user: `doc/NIGHTLY_BETA.md`, ADR 0055. Check plist/worktree/power and generated notes without uploading: `ios/scripts/nightly/nightly_beta.sh --dry-run` |
| TestFlight / App Store | `bundle exec fastlane beta` (runs all UI tests first, about 1.5 h, then waits for processing; the internal group gets the build through its automatic distribution; `skip_ui_tests:true`, `skip_distribution:true` (no wait), `changelog:"…"` or `changelog_file:<path>` for "What to Test") / `bundle exec fastlane release` (only when asked, from a pushed `release/ios-<x.y.z>` branch; runs `test_all` and `ui_test_all`, uploads with pilot, then tags `ios/<x.y.z>+<build>`; never submits; `dry_run:true` checks only, `skip_tests:true`; ADR 0068, `/ios-release`). Build numbers are reserved machine-wide from App Store Connect; the Xcode project doesn't change (ADR 0043; dry run: `build_number app:beta`) |
| Tag the approved App Store build `ios/v<x.y.z>` (ADR 0068) | `bundle exec fastlane tag_approved_release version:<x.y.z>` (`dry_run:true` reads App Store Connect and tags nothing; `/ios-release finish`). Test: `ruby fastlane/test/release_flow_test.rb` |
| Signed App Store archive and `.ipa`, no upload | `bundle exec fastlane archive app:<beta\|release>` (after changes to the project, signing or build settings) |
| App Store listing and tips (`fastlane/metadata/`, `age_rating.json`, `in_app_purchases.yml`; ADR 0061) | `bundle exec fastlane check_metadata` (offline) / `upload_metadata dry_run:true` and `upload_tips dry_run:true` (read-only) / without `dry_run` only when asked: they overwrite App Store Connect, and never submit / `verify_metadata`. Tests: `ruby fastlane/test/app_store_metadata_test.rb`, `ruby fastlane/test/store_upload_test.rb` |
| Upload the App Store screenshots in `fastlane/screenshots/` (ADR 0065) | `bundle exec fastlane upload_screenshots dry_run:true` (read-only: lists what App Store Connect holds) / without `dry_run` only when asked: replaces each language's screenshots, never submits, then reads them back (`languages:<a,b>` for some). Test: `ruby fastlane/test/store_screenshot_upload_test.rb` |

- `package:` is the package's **directory name** and must have a `Tests/` folder: About, Accounts, ActionAnalytics, Analytics,
  AppleFileStorage, AppLock, AppUI, AutomergeStore, Budgets, Categories, CoreDomain, CoreUI, CoreUtilities, Currencies, DevTools, Export, Favorites,
  Help, IconPicker, Icons, Integration, IntroGuide, Monetization, Overview, Recurring, Settings, SharedAccess, SQLiteStore,
  StorageApi, Tags, Transactions, VoiceInput, WalletPayments. (CSV parsing → `package:Export`.) `LocalFileStorage`,
  `DocumentFileStorage`, `ReminderAlarms`, `SpeechInput` and `UsageReporting` are Android's: `../android/scripts/test.sh android`.
- The project needs Xcode 27.2 or later (JSON format, `project.xcproj`, ADR 0058). Don't hand-edit its IDs, and don't
  use `agvtool` or fastlane actions that read or edit the project: they don't know the format.
- `MARKETING_VERSION` (always `x.y.z`) is in `Config/Shared.xcconfig` and changes only on `main` (ADR 0068).
- Bundle IDs, the App Store ID, the iCloud container, the `.keep` type identifier and the tip product prefix are in `Config/*.xcconfig`; never
  set them in the project or write them in Swift (ADR 0060). So is `KEEP_TIPS_ENABLED`, the switch that hides Support Keep and the
  support card: NO in Release for 1.0. Turning tips on for a release: ADR 0045's update of 2026-12-14.
- Open and build `Keep.xcworkspace`, not the project: it also holds every package with `Tests/`.
  Test plans (`KeepTests/`): `UnitTests` (scheme default: the app's unit tests and every package's
  test target), `UITests` (UI suites), `Screenshots`, `CI` (both, pruned per PR in Xcode Cloud). A new package
  with `Tests/` goes into the workspace, `UnitTests` and `CI`; a new UI suite into `UITests`, `CI` and
  `scripts/ui_test_map.json` (`test_all` checks). All lanes share the worktree's one DerivedData; only a
  `configuration:Release` package run builds in the package folder (ADR 0052).
- Each worktree gets its own simulator `ET-<worktree folder>`, shut down after test lanes. Parallel unit tests
  run on one clone of it (`Clone 1 of ET-…`), which xcodebuild deletes after the run; test lanes and
  `cleanup_worktree` delete one a killed run left behind. Build and
  test lanes take a machine-wide lock, so worktrees queue instead of building at once ("Waiting for
  other xcodebuild runs…" names the holder). Run them in the background with a long timeout (UI suites
  take up to 10 min plus the wait, the full run about 45); the default 30-minute limit kills long runs.
- Failures are printed automatically. Logs are per worktree, under `fastlane/test_output/`:
  `grep ' error:' fastlane/test_output/logs/build.log | grep -v '^Note:'`,
  `grep -E '(error:|FAILED)' fastlane/test_output/logs/unit-tests.log` (`test_all`; `test_package` writes
  `<Package>-tests.log`, or `packages-tests.log` for several). A parallel run's log has no assertion messages;
  the lane prints them from the result bundle (`xcrun xcresulttool get test-results summary --path <…>.xcresult`).
  A UI-test run also writes the app's log per test (`app-logs/<Suite>/<test>.log`) and the app's
  console (`app-console.log`) next to its results; read those first when a UI test fails.

## Definition of done

Steps 1–3 run locally after each phase of a task, before its commit; step 4 once every phase is done.

1. `fastlane build` is green and the unit tests of the affected packages pass, in one run:
   `test_package packages:<…>` with every package you changed plus the packages that import an API you
   changed (its signature or behavior). Not `test_all`: it holds the machine-wide xcodebuild lock for minutes
   while other worktrees wait. Run `test_all` only when the user asks, or when a change reaches most packages
   (a CoreDomain, CoreUtilities, CoreUI or StorageApi type many features use, a shared build setting, the
   workspace or test plans).
2. Screen changes: light/dark screenshots match the Penpot mockup (`ios-screen-screenshots` skill;
   run it first, it finds the most per minute), `fastlane build_ui_tests` is green, and the affected UI
   tests pass (`ios-ui-tests` skill). A task runs only the edited feature's tests, even after shared
   UI-test helper changes, and asks before anything broader (ADR 0063); a task checklist that still says
   "the UI suite passes" means this too.
3. `fastlane lint` reports nothing on your changes.
4. All phases done: push, open the PR ready for review (`backlog-task` skill, step Work), then run
   `fastlane cloud_tests` in the background (up to ~60 min). It waits for the PR's Xcode Cloud run of the affected
   unit and UI tests and must pass, or its local fallback must. A PR into `skip` also needs its "Android" run on
   GitHub to pass. Fix what they report, push, run them again. Don't run `ui_test_all` for this. Changes outside
   `ios/` (backlog, docs) need no cloud run (ADR 0054).
5. Self-check: walk your diff against `../.claude/rules/ios/swift-correctness.md` (failure paths, async,
   accessibility, tests) and grep comments, `///` docs and `doc/` for text the change made stale.
6. Docs change with the code: `doc/UI_STRUCTURE.md` (screens, navigation), `doc/ARCHITECTURE.md`
   (layers, flows), a new ADR in `doc/decisions/` for an architectural choice (with rejected
   alternatives), `../docs/contracts/` when the sync file or analytics events change, the package's
   `README.md` if it has one (AppUI, Integration, Transactions, Recurring, SQLiteStore, AutomergeStore, AppleFileStorage, StorageApi, Icons).
7. The backlog task is finished as in the `backlog-task` skill: ACs and Definition of Done checked, final
   summary written, `python3 -I scripts/check_backlog_task.py --require review` passes (from the repo root).
   Say the PR is ready to merge only after item 4's runs passed: the user merges with `/merge-pr`, which runs
   no tests or checks.

## Swift rules (every change)

Full rules: `../.claude/rules/ios/swift-style.md` (layout) and `swift-correctness.md` next to it (what reviews
find). Claude Code loads both on any `.swift` file; other agents read them before editing Swift.

- Type body order: `Public Variables` (incl. `internal`, `private(set)`) → `Constructors` →
  `UI Structure` (views: `body` + child view properties) → `Public Methods` → `Private Variables`
  (views: view-state wrappers, then dependencies) → `private enum Constants`. Each with `// MARK: - `.
- Then one extension per protocol conformance, then `private extension` with **all** private methods.
- Two or more services → `<TypeName>Deps` protocol above the type, `typealias Deps = …` as the type's
  first line, `init(deps: Deps, …)` with `deps` first.
- An `init` with 2+ parameters: one parameter per line.
- ViewModels: `@MainActor @Observable final class`, `init(deps:)`; streams are `AsyncStream`s read in `.task`. No
  Combine, `ObservableObject` or `@Published` in any package, tests included (ADR 0074; lint fails).
- Inits only store and bind; launch work goes behind `start()` called from `AppLaunchTasks.run()`.
- No user-facing string or icon name literal (SF Symbol or glyph) in feature code; magic numbers in `Constants`.

## Module rules

- **The folder says which app ships a package** (ADR 0087): `../shared/` both, `Packages` only iOS,
  `../android/Sources` only Android. `shared/` depends on neither of the others, and those two not on each other. A
  package in `shared/` builds for Android; a feature moves there, in a move-only commit, when its Android screen is ported.
- Features import Core packages, services, and sibling **`*Api` packages only**, never a sibling's
  main package. Only `Integration` (composition root) imports implementations; `AppUI` sees `*Api` packages and
  Core. `fastlane lint` checks the whole graph (table: `doc/ARCHITECTURE.md`, ADR 0057).
- `@Injected` only for Container keys of the same module. Anything that needs two features' types is
  registered in Integration's `Container+<Feature>.swift` (with a comment why) and reaches its consumer through
  Deps; AppUI's is `AppUIDeps`.
- Features with screens expose them through a views factory (protocol in the Api package); AppUI
  routers never build ViewModels. Guide: `doc/VIEWS_FACTORY_PATTERN.md`; new module: the
  `ios-add-feature-module` skill.
- Packages with a `README.md` (AppUI, Integration, Transactions, Recurring, SQLiteStore, AutomergeStore, AppleFileStorage, StorageApi, Icons):
  read it before changing that package.
- Use cases `{Verb}{Entity}UseCase` (+`Impl`); repository protocols in CoreDomain, implementations
  `*RepositorySQLiteImpl` in SQLiteStore. Features resolve repositories through the keys in `StorageApi`
  and never depend on SQLiteStore, AutomergeStore or AppleFileStorage; Integration registers the implementations
  (`Container+StorageRegistration.swift`). Feature tests register mocks for the keys they use.

## Localization and icons

- Each package owns its strings: `Sources/<Target>/Localization/Strings+<Feature>.swift` +
  `Sources/<Target>/Resources/Localizable.xcstrings` (`bundle: .module`). Strings used by 2+ features go
  in `Strings.Common` (Assets). App Intents strings stay in `Keep/Localizable.xcstrings`;
  Siri phrases (a set per locale) in `Keep/AppShortcuts.xcstrings`.
- Every key has all 21 locales: en, en-GB, pt-BR, ru, de, es, fr, it, pt, nl, sv, nb, da, fi, pl, cs,
  sk, uk, ro, hu, sr-Latn (Serbian, Latin script only). Check with `python3 -I scripts/check_xcstrings_locales.py`.
  Workflow: the `ios-add-localization` skill.
- Shared code formats dates, numbers and names with `Locale.app` and `Calendar.app` (CoreUtilities): Android's
  `Locale.current` is always `en_001`. So `.formatted(….locale(.app))` and `formatter.locale = .app`.
- The app's name is `AppConstants.name` (Assets). Strings hold the token `{appName}` and their accessor ends in
  `.resolvingAppName()`; never type the name into a string (the skill lists the three exceptions).
- Icon names: `Icons.<Feature>.*` in `shared/Core/Assets/Sources/Assets/Icons/Icons+<Feature>.swift`.
- Two icon systems, never mixed:
  - **Colorful catalogue** for user data: transaction rows, category lists and buttons, account lists and
    buttons, favorites. Render with `CatalogOrSystemIcon` / `CategoryIconView`; defaults come from
    `CatalogIconID` (account types: `AccountType.iconId`), never from `Icons.*`.
  - **Phosphor glyphs** (`Icons.*`, ADR 0051) for app chrome: tab bar, toolbars, settings, about, menus,
    empty states. Render with `Image(icon:)` / `Label(_, icon:)` (Assets; `weight: .bold` where the control
    draws semibold or heavier; the tab bar uses the `.fill` glyph when selected). Glyph ids come from
    `design/icons/icons.json` (`design/icons/README.md` → Adding a glyph). Never `Image(systemName:)`: lint
    fails on it (`sf_symbol_literal`); only Face ID, Touch ID, Optic ID and the Apple Pay draft marker stay SF
    Symbols, inside the helper. Many glyph names (`folder`, `wallet`, `car`, `house`) are also catalogue
    ids, and `CatalogOrSystemIcon` would draw the colorful image.
- The catalogue: `IconCatalog` in `shared/Core/Icons` (bare ids like `"salad"`, images under `Colorful/`).
  Source of truth is `scripts/icon_catalogue_source.json` (ids/sections) plus `IconMetadata-<locale>.json`
  (names/keywords, check: `bundle exec fastlane validate_icons`). Only the six card icons' images are
  tracked in git; the rest are merged at build time from `~/.config/keep/icons/` by the fastlane lanes
  (`scripts/merge_icons.py`, KEEP-160) — a fresh clone without that folder builds cards-only with
  placeholders. Package README and ADR 0022.

## Path-scoped rules

Claude Code loads these when it reads or edits a matching file. Other agents: read the rule before
editing such files.

| Rule | Applies to |
|---|---|
| `../.claude/rules/ios/swift-style.md` | Any Swift file |
| `../.claude/rules/ios/swift-correctness.md` | Any Swift file: state, async, a11y, failures (what reviews find) |
| `../.claude/rules/ios/navigation.md` | AppUI, `*Api` packages, views factories, screens |
| `../.claude/rules/ios/analytics.md` | Presentation code, screens, AppUI, Analytics, app target |
| `../.claude/rules/ios/ui-tests.md` | `*Screen.swift`, `*Sheet.swift`, UI tests |
| `../.claude/rules/ios/unit-tests.md` | Package unit tests (`Packages/**/Tests/`, `../shared/**/Tests/`, `../android/Tests/`) |
| `../.claude/rules/ios/storage.md` | SQLiteStore, AutomergeStore, AppleFileStorage, LocalFileStorage, DocumentFileStorage, StorageApi, CoreDomain |
| `../.claude/rules/design.md` | Design tokens, `CoreUI/DesignSystem`, `Colors.xcassets` |

## Skills

`ios-add-feature-module`, `ios-add-localization`, `ios-ui-tests`, `ios-screen-screenshots`,
`ios-store-screenshots-penpot`, `ios-store-screenshots-simulator`, `ios-review-pr`
(PR review; `--light` for routine PRs), `ios-beta` (TestFlight upload of the branch without UI tests, with
release notes; user-run), `ios-release` (App Store release flow: cut, upload with tag, merge-back, approval tag;
ADR 0068; user-run), `sf-symbols-to-penpot`, `cleanup-worktree`, `xcode`; repo-wide
`backlog-task`, `backlog-start`, `merge-pr` (in `../.claude/skills/`).

## Don't

- Don't edit a shipped migration in `LocalStoreMigrator`; add a new one with a test (ADR 0039).
- Don't hand-edit `Colors.xcassets` or `design/tokens.json`; re-export from Penpot and regenerate.
- Don't run `beta` / `release` / `nightly_beta` (except `dry_run:true`) unless asked. Pushing the task branch
  and opening its PR follow the root AGENTS.md (allowed without asking).

## Docs (`doc/`)

| Path | Role |
|---|---|
| `ARCHITECTURE.md` | How the app works today |
| `UI_STRUCTURE.md` | Screen tree and navigation (iOS) |
| `NIGHTLY_BETA.md` | Nightly TestFlight runbook: install, bootstrap tag, logs, pause |
| `VIEWS_FACTORY_PATTERN.md` | How features expose screens to AppUI |
| `decisions/` | One ADR per decision, incl. rejected alternatives. Read before an architectural change |
| `archive/` | Finished plans from before the backlog, historical. Not current |

Tasks, specs and plans (incl. the Calm Native redesign) live in `../backlog/` (see `../AGENTS.md` → Tasks).
