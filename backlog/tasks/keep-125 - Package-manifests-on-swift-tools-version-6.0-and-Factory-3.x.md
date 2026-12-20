---
id: KEEP-125
title: Package manifests on swift-tools-version 6.0 and Factory 3.x
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T16:27:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies: []
references:
  - https://github.com/hmlongco/Factory
  - https://swiftpackageindex.com/hmlongco/Factory
  - .claude/skills/ios-add-feature-module/SKILL.md
  - https://github.com/vpogorelskiy/Keep/pull/5
type: chore
project: ios
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 0 (KEEP-113). **Base branch:** `main`. Framework-neutral and small.

### Why
- Skip Fuse builds with the Swift 6 toolchain and the Swift SDK for Android. All package manifests are on `swift-tools-version: 5.9`.
- Swift Package Index shows Factory building for Android only from 3.x. The app is on 2.x (`from: "2.3.0"` in AppUI, resolved 2.5.x).

### Scope
1. Every `ios/Packages/**/Package.swift` → `swift-tools-version: 6.0` with `swiftLanguageModes: [.v5]`. Strict concurrency stays as it is: Swift 6 language mode is a separate decision.
2. Factory → 3.x in every manifest. Fix the call sites the 3.x API changes (check the scope and `@Injected` API changes in the release notes).
3. Update the package template in the `ios-add-feature-module` skill and any version mentioned in `ios/AGENTS.md`.

### Coordination
KEEP-120 and KEEP-119 rewrite many manifests. Land this between them, or right after them, to avoid conflicts.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Every Package.swift under ios/Packages uses swift-tools-version 6.0 and Swift 5 language mode
- [x] #2 Factory resolves to 3.x in Package.resolved and every package that uses it
- [x] #3 fastlane build, test_all and lint are green
- [x] #4 The ios-add-feature-module skill's manifest template matches the new header and Factory version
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
Findings (2026-12-20)
- 55 manifests, all tools 5.9; 29 depend on Factory `from: "2.3.0"` (resolved 2.5.3; one stale file 2.4.5). Toolchain: Swift 6.4.2, Xcode 27.2.
- Latest Factory is 3.7.1 (tools 6.1, iOS 15.2). 3.x has no `Factory` product: it is `FactoryKit`, so 130 files change `import Factory` to `import FactoryKit`.
- 3.x factory closures are plain `() -> T` (2.5.x: @Sendable). The repo already uses `self { MainActor.assumeIsolated { ... } }`, so no rewrite is expected; the build confirms it.
- `AutoRegistering`, `Container.shared` (@TaskLocal), `reset()`, `@Injected`, `@LazyInjected`, `ParameterFactory` keep their API. 3.3.0 changes `.graph` scope only, which we don't use. `FactoryTesting` is not needed.
- 3.x adds a dependency on swift-docc-plugin (and swift-docc-symbolkit), a build-time plugin that will appear in Package.resolved.
- KEEP-119/120 have no task files here; the StorageApi seam is in place, so they look finished. KEEP-124 and KEEP-128 worktrees have no committed ios/ changes yet.

Phase 1: manifests
- All 55 `Package.swift`: `swift-tools-version: 6.0` plus `swiftLanguageModes: [.v5]` (last argument of `Package(...)`). No other setting changes.
- Build and test (below), commit. Kept apart from phase 2 so a failure can be attributed.

Phase 2: Factory 3
- 29 manifests: `from: "3.7.1"`, product `FactoryKit` (package stays `Factory`).
- `import Factory` -> `import FactoryKit` in sources, tests and `Keep/KeepApp.swift`; keep imports sorted.
- Fix whatever else the build reports. A fix that would change behavior (scope, isolation, when something is created) is raised with the user first.
- Package.resolved: the workspace and project files are updated by the Fastlane build. The tracked per-package files are updated with `swift package resolve --package-path <dir>` (resolution only, no xcodebuild); check that only Factory and the docc pins change.

Phase 3: docs
- `ios-add-feature-module` skill: manifest template header, `swiftLanguageModes`, `FactoryKit` product and import.
- Grep `ios/doc`, AGENTS.md files and rules for stale mentions. No ADR: a dependency upgrade, and the Swift 5 language mode is already decided in the task.

Failure paths
- No new runtime I/O and no new user-facing states or logging.
- Resolution fails or pins drift in Xcode Cloud (it uses the committed workspace Package.resolved): the cloud build fails; commit the resolved file from the local build.
- Isolation or Sendable errors after the upgrade: compile time; fix at the call site.
- A `MainActor.assumeIsolated` factory resolved off the main actor would trap, as today; covered by the existing Integration registration tests and UI tests.
- Registration order or scope regression (unregistered storage key stops the app): Integration's StorageRegistration/ContainerRegistrations tests and app launch in UI tests.
- Release-only compile differences: a Release archive (no upload).
- Conflicts with KEEP-128 or other branches adding `import Factory` or a manifest: whoever merges second rebases; the build catches it.

Tests per AC
- AC1: a script check over every `ios/Packages/**/Package.swift` for the header and `swiftLanguageModes: [.v5]` (expect 55 of 55).
- AC2: grep every tracked Package.resolved for the factory version (3.7.x, no 2.x), no `product(name: "Factory",` and no `import Factory` left.
- AC3: `fastlane build`, `test_all` (the change reaches every package), `lint`; also `build_ui_tests` and `archive app:release`. Then draft PR and `cloud_tests` (affected unit and UI tests).
- AC4: diff of the skill template against a migrated manifest.
No new unit tests: behavior does not change.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Implementation (2026-12-20)
- Phase 1 (tools 6.0, Swift 5 mode): test_all 2877 tests, 2873 passed, 4 skipped, 0 failed.
- Phase 2 (Factory 3.7.1): the only source change is import Factory -> import FactoryKit (130 files); no call-site fixes. test_all: same counts. No warnings in DI code.
- Plan correction: swift-docc-plugin does not appear in any Package.resolved (SwiftPM prunes it), so there is no new dependency.
- Keep.xcodeproj's Package.resolved is not rewritten by the lanes; it matched the workspace file before and was copied from it again.
- swift package resolve also pruned stale grdb.swift and automerge-swift pins from 11 per-package Package.resolved files (those packages no longer depend on them). No other version moved.
- Removed two pre-existing trailing commas in AppReview/Package.swift, which lint reports once the file is changed.

Local verification: fastlane build, build_ui_tests, lint and archive app:release green; test_all green (run before the trailing-comma fix, which build, build_ui_tests and the archive cover).

cloud_tests (2026-12-20) gave no result: Xcode Cloud started no run for the push, and the lane sees no open PR for the branch in Xcode Cloud. PRs #1-#5 of vpogorelskiy/Keep have no checks, and the latest listed runs are for a PR #109, so the workflow looks connected to an earlier repository (inference). The affected selection is everything: 33 unit targets (covered by test_all) and 25 UI suites, which need the user's decision locally (ADR 0063).

Three AppLaunchUITests passed locally (testAllTabsVisible, testAddTabPresentsFormFromEveryTabWithoutChangingSelection, testGearOpensSettingsFromEveryTabAndKeepsSelection). DoD #2 is n/a: no screen changes; build_ui_tests is green. The other UI tests of the affected selection have not run; the PR stays a draft until the user decides how to cover them. DoD #4: only the feature-module skill needed a change.

UI tests (2026-12-20): the user decided that no further UI test run is needed for this task. cloud_tests has no result (see above), so the PR is marked ready without it.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
What changed
- All 55 Package.swift files are on swift-tools-version 6.0 with swiftLanguageModes: [.v5].
- Factory 2.5.3 -> 3.7.1 (product FactoryKit) in 29 manifests; 130 Swift files change import Factory to import FactoryKit. No call-site changes.
- All 27 tracked Package.resolved files resolve Factory 3.7.1; stale grdb.swift and automerge-swift pins pruned from 11 per-package files.
- ios-add-feature-module skill template updated; two trailing commas removed from AppReview/Package.swift.

Why
Phase 0 of the Android (Skip) plan: Factory builds for Android only from 3.x.

Verification
- build, build_ui_tests, lint and archive app:release (no upload) green.
- test_all: 2873 passed, 4 skipped, 0 failed.
- Three AppLaunchUITests tests passed. The rest of the 25 selected UI suites were not run (user's decision), and cloud_tests gave no result.

Follow-ups
- Xcode Cloud starts no runs for PRs in vpogorelskiy/Keep; check which repository the PR Tests workflow is connected to.
<!-- SECTION:FINAL_SUMMARY:END -->
