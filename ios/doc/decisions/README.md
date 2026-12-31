# iOS decisions (ADRs)

One file per decision, including the alternatives that were rejected, so they aren't proposed again.
Read the relevant ones before an architectural change. Don't rewrite an accepted decision: add an
**Update** section to it, or write a new one that supersedes it and change the old one's status.

New decision: next free number, file `NNNN-short-slug.md`, plus a row in the table below.

```markdown
# NNNN. Short title

Status: Accepted (YYYY-MM-DD)

**Decision:** What was decided.

**Why:** The problem it solves.

**Rejected alternatives:** Other approaches and why they were ruled out.

**Consequence:** What this means for future work.
```

| # | Decision | Status |
|---|---|---|
| [0001](0001-storage-swiftdata-automerge-hybrid.md) | Storage Architecture: SwiftData + Automerge hybrid (NOT Automerge-only) | Accepted; local store superseded by 0039 |
| [0002](0002-di-factory.md) | Dependency Injection: Factory (not Swift Macros / Resolver / Swinject) | Accepted |
| [0003](0003-cross-feature-deps-protocols.md) | Cross-Feature Dependencies: Deps Protocol Pattern (not direct imports) | Accepted |
| [0004](0004-navigation-composition.md) | Navigation: layered composition (not a monolithic coordinator) | Accepted |
| [0005](0005-localization-centralized-superseded.md) | Localization: Centralized in Assets module (not per-feature .xcstrings) | Superseded |
| [0006](0006-theme-appstorage.md) | Theme: `@AppStorage("appColorScheme")` (not a published ViewModel) | Accepted |
| [0007](0007-ui-language-applelanguages.md) | UI Language Selection: `AppleLanguages` + restart (Option A) | Accepted |
| [0008](0008-per-package-localization.md) | Per-package localization (split of central Localizable.xcstrings) | Accepted |
| [0009](0009-swiftdata-schema-versioning.md) | SwiftData schema versioning (VersionedSchema + SchemaMigrationPlan) | Superseded by 0039 |
| [0010](0010-generic-sheet-presenter.md) | Generic sheet presenter (shared `SheetPresenter<Destination>`) | Accepted |
| [0011](0011-form-routing-modifiers.md) | Form routing via context-parameterized modifiers (not inline navigationDestination closures) | Accepted |
| [0012](0012-templates-merged-into-favorites.md) | Templates merged into Favorites (auto-upsert by description) | Accepted; auto-upsert superseded by 0066 |
| [0013](0013-single-file-automerge-sync.md) | Keep single-file Automerge sync; harden its merge semantics (2026-10-28) | Accepted |
| [0014](0014-money-amount-int64.md) | Money amounts are `Amount` (Int64 ten-thousandths), not `Double` | Accepted |
| [0015](0015-favorites-local-only.md) | Favorites are local-only (2026-10-30) | Accepted |
| [0016](0016-date-format-appdateformatter.md) | Date format setting: observable `AppDateFormatter` (not `@AppStorage`) | Accepted |
| [0017](0017-journal-edits-while-document-closed.md) | Edits made while the document is closed are journaled (2026-11-02) | Superseded by 0033 |
| [0018](0018-side-menu-removed-settings-sheet.md) | Side menu removed; Settings sheet hosts management destinations (2026-11-02, Calm Native B1) | Accepted |
| [0019](0019-explicit-startup-applaunchtasks.md) | Startup work is called explicitly from `AppLaunchTasks` (2026-11-03) | Accepted |
| [0020](0020-screen-screenshots-per-worktree.md) | Screen screenshots: per-worktree simulator, appearance switched by the lane, app-side fixtures (2026-11-04) | Accepted |
| [0021](0021-split-mode-of-add-transaction-sheet.md) | Split Transaction is a mode of the Add Transaction sheet (2026-11-03, Calm Native B04/B05) | Accepted |
| [0022](0022-icon-catalogue-bare-ids-keyword-metadata.md) | Icon catalogue: bare ids, namespaced PNG assets, per-locale keyword metadata, no pre-release migration (2026-11-05) | Accepted |
| [0023](0023-backlog-md-task-tracking.md) | Tasks, plans and the backlog live in Backlog.md; one task = one Orca workspace = one PR (2026-11-06) | Accepted |
| [0024](0024-accounts-net-worth-default-currency.md) | Accounts net worth is converted to the default currency (2026-11-03, Calm Native B6) | Accepted |
| [0025](0025-account-types.md) | Account types: eight types, retired values read as their replacement (2026-11-06, Calm Native B6) | Accepted |
| [0026](0026-overview-trends-transaction-sets.md) | Overview trends: which transactions count (2026-11-03) | Accepted |
| [0027](0027-category-deletion-undo.md) | Category deletion moves or unlinks transactions; Undo by snapshot and compare-and-set links (2026-11-05, Calm Native B9) | Accepted |
| [0028](0028-affected-ui-tests-per-task-full-suite-before-beta.md) | Tasks run affected UI tests; the full suite runs before beta (2026-11-08) | Superseded by 0063 |
| [0029](0029-currency-pins-and-custom-rates-device-only.md) | Currency pins and custom rates are device-only preferences (2026-11-05) | Accepted |
| [0030](0030-on-device-icon-search-and-suggestions.md) | Icon search and suggestions on device over the keyword metadata; picker as a feature package (2026-11-07, Calm Native B10b) | Accepted |
| [0031](0031-ui-test-preconditions-from-fixtures-logic-in-unit-tests.md) | UI tests get their data from fixtures; logic is tested in unit tests (2026-11-09) | Accepted |
| [0032](0032-voice-capture-sheet-on-device-parsing.md) | Voice capture: a recording sheet, on-device parsing with a regex fallback (2026-11-09) | Accepted |
| [0033](0033-blocking-recovery-instead-of-journal.md) | A blocking recovery screen replaces the journal of edits made while the document is closed (2026-11-10) | Accepted |
| [0035](0035-app-lock-separate-window.md) | App lock: a window above the app, device-only settings (2026-11-12, KEEP-073) | Accepted |
| [0036](0036-siri-two-turn-entry.md) | Siri: a two-turn voice entry, saved as a draft first, answered within a short budget (2026-11-11) | Accepted |
| [0037](0037-drafts-local-only.md) | Drafts are local-only (2026-11-12) | Accepted; refined by 0041 |
| [0038](0038-shared-access-incoming-files-classified-never-merged.md) | Shared access: incoming files are classified before anything is shown, and never merged (2026-11-11, KEEP-017) | Accepted |
| [0039](0039-local-store-sqlite-grdb.md) | The local store is SQLite through GRDB, rebuilt from the document, with no migration from SwiftData (2026-11-13, KEEP-045) | Accepted |
| [0040](0040-derived-tag-list.md) | The tag list is derived from transactions; one tag name rule; rename and delete in one store write (2026-11-16, KEEP-089) | Accepted |
| [0041](0041-recurring-rules.md) | Recurring rules: private or shared, local drafts, payment-based occurrence ids (2026-11-16, KEEP-077) | Accepted |
| [0042](0042-budgets-monthly-plan-from-income.md) | Budgets: a monthly plan from income, stored as lines (2026-11-17, KEEP-076) | Accepted |
| [0043](0043-build-numbers-reserved-machine-wide.md) | Build numbers are reserved machine-wide from App Store Connect, not bumped in the project (2026-11-19, KEEP-102) | Accepted; `release` uploads per 0068 |
| [0044](0044-app-calendar-and-period-model.md) | One app calendar for weeks; Custom and All time as periods without bounds of their own (2026-11-19, KEEP-029) | Accepted |
| [0045](0045-free-app-voluntary-donations.md) | Free app with voluntary donations (consumable IAPs); the UI says "tip" (2026-11-27, KEEP-105) | Accepted |
| [0046](0046-apple-pay-payments-through-a-shared-shortcut.md) | Apple Pay payments reach the app through a shared shortcut with a Wallet automation, as local drafts (2026-11-29, KEEP-103) | Accepted |
| [0047](0047-remove-projects.md) | Projects are removed from the app and retired in the file format (2026-11-30, KEEP-116) | Accepted |
| [0048](0048-home-tab-composed-from-feature-sections.md) | Home tab: composed in AppUI from feature-owned sections (2026-11-29, KEEP-094) | Accepted |
| [0049](0049-recurring-feature-module.md) | Recurring is its own feature module; Transactions reaches it through RecurringApi (2026-11-30, KEEP-100) | Accepted |
| [0050](0050-opt-in-analytics-consent-no-att.md) | Analytics and crash reports only after opt-in consent; no ads SDKs and no ATT prompt (2026-12-01, KEEP-114) | Accepted |
| [0051](0051-phosphor-glyphs-for-app-chrome.md) | Phosphor glyphs for app chrome on every platform, from one manifest; SF Symbols only for Face ID, Touch ID, Optic ID; the colorful catalogue stays for user data (2026-12-01, KEEP-115) | Accepted; iOS adoption pending |
| [0052](0052-one-unit-test-plan.md) | All unit tests run from one test plan in the app workspace: one build per run (2026-12-01, KEEP-122) | Accepted |
| [0053](0053-merchant-categories-in-the-document.md) | Apple Pay merchant categories are learned from confirmations and stored in the shared document (2026-11-30, KEEP-104) | Accepted |
| [0054](0054-xcode-cloud-pr-tests.md) | PRs run their affected tests in Xcode Cloud (one selection script for cloud and Mac), with a local fallback when a run is cancelled or the cloud is unavailable (2026-12-01, KEEP-123) | Accepted; updated by 0063, 0068, 0087 |
| [0055](0055-nightly-testflight-fastlane-launchd.md) | Nightly TestFlight builds: fastlane + launchd on the dev Mac, from a worktree on origin/main, marked by `nightly/*` git tags (2026-12-01, KEEP-083) | Accepted; updated by KEEP-171 |
| [0056](0056-parallel-unit-tests.md) | Unit tests run in parallel (one simulator clone), UI suites too in Xcode Cloud; worker cap CPU cores − 2, `test_workers:`/`ET_TEST_WORKERS` (2026-12-03, KEEP-156) | Accepted |
| [0057](0057-integration-module.md) | Integration is the composition root: the only module that sees implementations; AppUI gets features through `AppUIDeps`, and lint checks the module graph (2026-12-04, KEEP-119) | Accepted |
| [0058](0058-xcode-json-project-format.md) | The Xcode project uses the JSON format (`project.xcproj`, Xcode 27.2+); fastlane reads build settings from xcodebuild and archives from the workspace (2026-12-04, KEEP-155) | Accepted |
| [0059](0059-rename-to-keep.md) | The app is named Keep: one name constant, `{appName}` token in strings, `com.vpogorelskiy.keep` identifiers, `.keep` files |
| [0060](0060-app-identifiers-in-xcconfig.md) | App identifiers are build settings in per-configuration `.xcconfig` files (`ios/Config/`) and reach code through Info.plist (2026-12-07, KEEP-106) | Accepted |
| [0061](0061-app-store-listing-from-the-repo.md) | The App Store listing and tips are tracked in `fastlane/` and uploaded from there; never submits; review contact from the environment (2026-12-08, KEEP-165) | Accepted |
| [0062](0062-tipkit-contextual-tips.md) | Contextual tips use TipKit behind a SwiftUI hook; features report actions through `FeatureTipEventReporting` (2026-12-08, KEEP-084) | Accepted |
| [0063](0063-tasks-run-only-the-edited-features-ui-tests.md) | Tasks run only the edited feature's UI tests; the nightly runs them all (2026-12-11, KEEP-171) | Accepted |
| [0064](0064-app-store-screenshots-composed-from-captures.md) | App Store screenshots: per-language simulator captures with generated data, composed into the Penpot layout by a script at 6.9" and 6.3"; the lane never uploads (2026-12-10, KEEP-037) | Accepted, amended by 0065 |
| [0065](0065-app-store-screenshots-from-penpot-and-simulator.md) | The listing's App Store screenshots are exported from Penpot (en-US template row, texts swapped per language by `store_rows.js`, fit rules like the app); the simulator pipeline stays for checking against the app (2026-12-11, KEEP-037) | Accepted |
| [0066](0066-favorites-saved-by-explicit-selection.md) | Transactions don't read or write description; a favorite is saved with a transaction only when picked or named with the star, matched by id (auto-upsert by description removed); Edit keeps the stored description, Copy drops it (2026-12-13, KEEP-175) | Accepted |
| [0067](0067-splits-are-their-parts.md) | A split is stored as its parts sharing a `groupId`; no parent record, the Transactions list merges the parts into one row (2026-12-13, KEEP-173) | Accepted |
| [0068](0068-ios-release-flow.md) | iOS releases: short-lived `release/ios-<x.y.z>` branches off `main`, an `ios/<x.y.z>+<build>` tag per App Store upload, `ios/v<x.y.z>` on the approved build's commit, merge-backs with merge commits, the version set only on `main` (2026-12-14, KEEP-180) | Accepted |
| [0069](0069-app-icon-badge-counts-drafts.md) | The app icon badge counts every draft waiting for review; `.badge` joins the existing permission requests (no new prompt, no in-app switch); `DraftBadgeUpdater` starts at launch, also in background launches for App Intents (2026-12-15, KEEP-184) | Accepted |
| [0070](0070-firebase-config-outside-the-repo.md) | The Firebase config isn't in git: the build takes it from a git-ignored copy in the checkout, else `~/.config/keep/firebase/<Configuration>/`; Beta and Release fail without it, Debug builds and runs with analytics off; no stand-in in Xcode Cloud (2026-12-16, KEEP-158) | Accepted |
| [0071](0071-source-available-polyform-noncommercial.md) | The project is source-available under PolyForm Noncommercial 1.0.0 (commercial use by separate written license); name/logo/app icon, `docs/legal/` and third-party assets are outside it; `docs/contracts/` is CC BY 4.0 (2026-12-17, KEEP-160) | Accepted |
| [0072](0072-code-comment-convention.md) | Code comments: `///` documentation at the API boundary (self-evident declarations exempt), `//` only for the why, never narration, restated names or commented-out code; `swift-style.md` states it, `check_swift_style.py` checks the mechanical parts (2026-12-17, KEEP-189) | Accepted |
| [0073](0073-storage-provider-seam.md) | Storage-provider seam: `SpaceFileProvider`/`SpaceFile` in AutomergeStoreApi; the document core and the merge (with ETag-style retry) stay in AutomergeStore, the iCloud file layer moves to `AppleFileStorage`, which moves bytes only; lint enforces both sides (2026-12-14, KEEP-127) | Accepted |
| [0074](0074-observable-view-models-and-asyncstream.md) | View models are `@Observable` and owned by `@State`; repository streams are `AsyncStream`s read in `.task`; piloted on Tags, the rest follows in KEEP-133 to 136 (2026-12-20, KEEP-128) | Accepted |
| [0075](0075-skip-integration-branch.md) | Skip-specific work goes to a `skip` integration branch until the Android app is ready: label `skip-branch`, a sync script that pushes only a building merge, finished tasks copied to `main`'s backlog (2026-12-20, KEEP-124) | Accepted |
| [0076](0076-android-build-is-opt-in.md) | The shared packages build for Android only when `KEEP_ANDROID=1` (iOS resolves nothing new); OpenCombine stood in for Combine until KEEP-136 (2026-12-20, KEEP-129) | Accepted |
| [0077](0077-automerge-core-on-android.md) | Automerge on Android: upstream automerge-swift at the iOS app's revision with a 3-line patch, its Rust core built per ABI by `android/scripts/build-automerge.sh` into a per-triple static-library bundle, once per machine in a cache all worktrees share; a round-trip test with fixtures from both platforms (2026-12-21, KEEP-130) | Accepted |
| [0078](0078-grdb-with-bundled-sqlite-on-android.md) | SQLiteStore on Android: GRDB at the iOS app's revision with a manifest patch that compiles the pinned SQLite amalgamation (FTS5, snapshots), prepared once per machine by `android/scripts/prepare-grdb.sh`; iOS keeps the system SQLite (2026-12-21, KEEP-131) | Accepted |
| [0079](0079-android-icons-material-symbols.md) | On Android, symbol sets drawn with Material Symbols stand in for SF Symbols under the SF names; the catalogue icons are shared (2026-12-21, KEEP-132) | Accepted |
| [0080](0080-skip-go-decision.md) | Go for Skip Fuse: the Android app runs on the shared Swift packages, which stayed in `ios/Packages` until 0087; Flutter (KEEP-046) is archived; spike numbers, rejected alternatives and open risks (2026-12-22, KEEP-113) | Accepted; amended by 0087 |
| [0081](0081-apple-api-seams.md) | Shared code imports no Apple-only framework (lint): per-platform capabilities sit behind small protocols implemented in Integration (`LogBackend`, `WordLemmatizing`, `ConnectivityService`, notification, badge and background-task seams), file-format hashes are shared pure Swift (`SHA1Hasher`, `SHA256Hasher`), singletons get a backend installed at launch; swift-crypto and `#if canImport` rejected |
| [0082](0082-platform-presenters-for-uikit-views.md) | Shared screens present system UI (share, export, open, document browser, anchored popover) through CoreUI's `PlatformPresenters`; the UIKit side is `Services/AppleSystemUI`, registered by Integration; one native share sheet; the categories list stays UIKit under `#if os(iOS)`; lint rejects UIKit representables in shared packages (2026-12-22, KEEP-138) | Accepted |
| [0083](0083-shared-packages-android-ci.md) | Every shared package builds for Android through one umbrella, the target `SharedPackages` of `android/Package.swift`; GitHub Actions (`ubuntu-24.04`) builds it and runs four packages' tests on an emulator, on PRs into `skip` and pushes to it; the module-graph lint keeps the set complete; Xcode Cloud, macOS and self-hosted runners rejected (2026-12-28, KEEP-139) | Accepted; amended by 0087 |
| [0084](0084-android-composition-root-and-local-space.md) | Android's composition root is `android/Sources/Keep`, not Integration; the local space file is a `SpaceFileProvider` in its own module `LocalFileStorage`; use cases of packages not yet built for Android are adapted in the app; a shared composition package rejected (2026-12-28, KEEP-140) | Accepted; amended by 0087 |
| [0085](0085-shared-overview-charts.md) | Overview's donut and line chart are one SwiftUI `Shape` implementation for iOS and Android, with unit-tested geometry in `Overview/Presentation/Charts`; Swift Charts dropped on iOS; Vico, a Compose Canvas and keeping Swift Charts on iOS only rejected (2026-12-28, KEEP-145) | Accepted |
| [0086](0086-android-shared-file-through-the-storage-access-framework.md) | On Android a shared space is a document the user picks (Storage Access Framework), behind the provider seam in `DocumentFileStorage` (`android/Sources`): read, compare, merge, write; a working copy in the app's storage; saves wait only for that copy; modification dates as versions, failing saves and Drive's API rejected (2026-12-29, KEEP-142) | Accepted |
| [0087](0087-swift-packages-by-app.md) | A Swift package's folder says which app ships it: `shared/`, `ios/Packages`, or a target of `android/Package.swift`; `shared/` depends on neither of the others and builds for Android; lint checks both; one Android manifest with the umbrella as a target; one top-level `Packages/`, folders inside `ios/Packages` and a package per Android module rejected (2026-12-30, KEEP-203) | Accepted |
| [0088](0088-android-settings-and-monetization-api.md) | Settings on Android: the shared screens in a full-screen cover, with rows hidden where a service is `nil` (app lock, reminders, usage statistics, tips); `MonetizationApi` in `shared/`; the per-app language; Android's own category list with `onMove`; `#if` around rows, do-nothing services and a destination per tab rejected (2026-12-30, KEEP-146) | Accepted |
| [0089](0089-android-voice-input.md) | Android voice input: the shared sheet and regex parser over `android.speech.SpeechRecognizer`; sessions are restarted at pauses and joined; the on-device engine first, the phone's speech service otherwise; one level bar; stopping on silence, a segmented session, a Compose waveform and an own speech model rejected (2026-12-31, KEEP-147) | Accepted |
| [0090](0090-android-app-lock.md) | App lock on Android: `AppLock` in `shared/`; the lock is a full-screen dialog window, and the content doesn't recompose while it is up, so nothing opens above it; `FLAG_SECURE` as long as App lock is on; `BiometricPrompt` with class 2 biometrics or the device credential; a Compose overlay, a second activity, the flag only while locked and Keystore-bound biometrics rejected (2026-12-31, KEEP-149) | Accepted |
| [0091](0091-android-recurring-reminders.md) | Recurring reminders on Android: the shared scheduler over a file of pending reminders and one inexact alarm (`setWindow` and `setAndAllowWhileIdle`), so no exact-alarm permission; up to 10 minutes late, about an hour in Doze; none after a force stop until Keep is opened; SkipUI's WorkManager center, exact alarms and an alarm per reminder rejected (2026-12-31, KEEP-150) | Accepted |
| [0092](0092-android-end-to-end-tests-with-maestro.md) | Android end-to-end tests are Maestro flows over the debug app, found by the shared identifiers, starting from committed space files copied in with `run-as` (no switch in the app); CI runs them after a merge into `skip` and nightly, with the APK built on a Mac runner; Compose UI tests, a fixture launch argument and a run per pull request rejected (2026-12-31, KEEP-151) | Accepted |
| [0093](0093-android-analytics-with-consent.md) | Analytics and crash reports on Android: Firebase's Kotlin SDK behind a tested consent service, started only after Share (its start-up content provider is removed); Crashlytics held at 20.0.6, before heap dump uploads; no messages in reports, no native crash dumps, no ad permissions; config outside the repo, debug builds are `.dev`; SkipFirebase and the google-services plugin rejected (2026-12-31, KEEP-148) | Accepted |
