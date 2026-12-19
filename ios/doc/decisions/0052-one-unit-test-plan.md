# 0052. All unit tests run from one test plan in the app workspace: one build per run (2026-12-01)

Status: Accepted (KEEP-122)

**Decision:**
- `KeepTests/UnitTests.xctestplan` holds the app's `KeepTests` and the test target of every
  package that has `Tests/` (`container:Packages/<Group>/<Dir>`, `<Dir>Tests`). It is the `Keep`
  scheme's default plan (Cmd+U, Xcode Cloud).
- Every such package is also a `FileRef` in `Keep.xcworkspace` (next to the project, which still
  depends on the packages it links). Xcode offers a package's test targets to a test plan only when the package
  is in the workspace; a package the project merely depends on (`XCLocalSwiftPackageReference`) fails with
  "isn't a member of the specified test plan or scheme".
- `fastlane test_all` runs that plan as one `xcodebuild test -workspace`: one build graph, the worktree's one
  DerivedData. `fastlane test_package package:<Dir>` runs one target of it (`-only-testing:<Dir>Tests`) in the
  same DerivedData. Before running, both check that every package with `Tests/` is in the plan and the
  workspace, and fail with its name otherwise, so a new package's tests can't silently stop running.
- DerivedData is keyed by the container, so `build`, `build_ui_tests` and the UI and screenshot lanes also build
  the workspace. `beta` and `release` archived from the project until ADR 0058.
- `test_package configuration:Release` (benchmarks) still runs `xcodebuild test` in the package folder: a
  Release run through the app scheme would compile the whole app in Release. It is the one path that makes
  a second DerivedData folder.
- The UI suites moved to their own plan, `UITests.xctestplan` (was `Keep.xctestplan`, which held unit
  and UI tests and was split with `skip_testing`). `Screenshots.xctestplan` is unchanged.
- Test targets run one after another on the worktree's simulator, as before (no parallel simulator clones).
  Superseded by ADR 0056: unit tests now run in parallel test runners on one clone.

**Why:** `test_all` ran the app's unit tests, then one `xcodebuild test` per package in the package folder
(29 runs). Each run had its own DerivedData and rebuilt the shared dependencies (Core packages, Automerge,
GRDB, Factory, Firebase for AppUI), so one worktree made 30 DerivedData folders (17.7 GB) and kept the CPU busy for most of the run while other worktrees waited on the xcodebuild lock.
Xcode Cloud (KEEP-123) also runs one scheme or test plan per test action. Measurements: KEEP-122 notes.

**Rejected alternatives:**
- *Keep the per-package runs with one shared `-derivedDataPath`:* each package is its own workspace, so
  builds would still not share products and would invalidate each other's build descriptions.
- *Reference the packages from the project only (`XCLocalSwiftPackageReference`, linked or not):* tried
  first; xcodebuild doesn't treat their test targets as members of the plan.
- *Package test targets in `Keep.xctestplan` next to the UI suites:* every UI lane would have to
  skip 30 targets by name; two plans keep each run's contents obvious.
- *Parallel testing (simulator clones):* more RAM per run on 16 GB machines that already run several
  worktrees. Revisit if the test phase, not the build, becomes the slow part. Revisited in ADR 0056 (KEEP-156): turned on.

**Consequence:**
- A new package with `Tests/` needs a `FileRef` in `Keep.xcworkspace` and an entry in
  `UnitTests.xctestplan` (`ios-add-feature-module` skill, `.claude/rules/ios/unit-tests.md`).
- Open `Keep.xcworkspace` in Xcode, not the project: Cmd+U then runs the same plan. The workspace has
  its own `Package.resolved` (`xcshareddata/swiftpm/`); a dependency change updates both it and the project's.
- Xcode Cloud (KEEP-123) builds the workspace.
- Task checks run the affected packages, not `test_all`: `test_package packages:<A>,<B>` (one `xcodebuild` run, several
  `-only-testing` targets) for the changed packages and those that import a changed API (`ios/AGENTS.md` →
  Definition of done). `test_all` is for a user request or a change that reaches most packages.
- A compile error in any package's tests fails the whole `test_all` build; before, the other packages still ran.
- `cleanup_worktree` also removes `build/` folders inside packages, left by package-folder builds.
