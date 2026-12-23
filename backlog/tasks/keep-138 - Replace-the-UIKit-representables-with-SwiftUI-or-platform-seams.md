---
id: KEEP-138
title: Replace the UIKit representables with SwiftUI or platform seams
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-23T16:21:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-113
references:
  - backlog/tasks/keep-118 - Reorder-categories.md
  - https://github.com/vpogorelskiy/Keep/pull/21
type: chore
project: ios
ordinal: 16000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2. **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Why
The 7 `UIViewRepresentable`/`UIViewControllerRepresentable` wrappers don't exist on Android: the share sheets, the document picker and browser, the UIKit drag in `CategoriesListView`, and `WindowSceneReader`. Each needs a SwiftUI version that SkipUI supports, or a protocol with a per-platform implementation.

### Scope (decide per wrapper in the plan)
- **Document picker and browser** → `.fileImporter` / `.fileExporter` where the iOS flow allows it. If iCloud flows need UIKit, a `DocumentPicking` seam whose Android side uses the Storage Access Framework (KEEP-142).
- **Share sheet** → `ShareLink` with `Transferable` on iOS. SkipUI's `ShareLink` shares only text and URLs, so sharing a `.wg` or CSV file goes through a `FileSharing` seam (Android: an `ACTION_SEND` intent with a FileProvider URI).
- **Categories drag reorder** → SwiftUI `onMove`/`draggable`. Coordinate with **KEEP-118** (Reorder categories), which changes the same view; do this after it or fold it in.
- **WindowSceneReader** → remove it, or keep it as iOS-only code used only from Integration or the app target.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 No UIViewRepresentable or UIViewControllerRepresentable remains in feature packages or CoreUI, except iOS implementations behind a protocol registered from Integration and the UIKit categories list (CategoriesListView) under #if os(iOS)
- [x] #2 File sharing, document picking and category reordering work as before on iOS; the UI suites that cover them pass
- [x] #3 Light/dark screenshots of the touched screens are unchanged (the Export and Import share UI becomes the native share sheet, by decision)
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
## Findings
- There are 8 representables, not 7. CoreUI has `ShareSheet`, `ActivityShareSheet`, `DocumentExportPicker`, `DocumentOpenPicker` and `PopoverPresenter` (the Custom period popover). AppUI has `DocumentBrowserSheet`, Categories has `CategoriesListView` (a whole `UICollectionView` plus `SectionDragController`), and AppLock has `WindowSceneReader`.
- SkipUI stubs `.fileImporter`/`.fileExporter`, and its `ShareLink` shares only String/URL. Every file flow therefore needs a seam on Android; the SwiftUI APIs don't help there. On iOS the UIKit versions also do things the SwiftUI ones can't: the iCloud "Collaborate / Send Copy" control, and export-by-move.
- `origin/skip` wraps the CoreUI wrappers in `#if canImport(UIKit)`. Moving them here will conflict at the next skip sync (resolve it with the user).
- KEEP-118 doesn't exist in the backlog, and whole-section plus child reorder has already shipped in `CategoriesListView`. Nothing is left to coordinate, so drop the dependency.

## Decisions (user, 2026-12-22: Categories under `#if os(iOS)` with AC #1 loosened; share wrappers merged)
1. **Seam `SystemSheets` in CoreUI** (protocol + `EnvironmentValues.systemSheets`), with view modifiers: `.shareFileSheet` (one file, `onComplete(Bool)`), `.exportFileSheet` (move to a chosen location), `.openDocumentSheet` (content types, opens in place) and `.documentBrowser` (open or create with a template, used by DocumentRecovery). The modifiers keep each call site to one line.
   - The default value logs a fault and shows nothing (previews and tests). The iOS implementation sets it at the root.
   - Environment rather than Factory: CoreUI doesn't depend on Factory, and the environment carries into sheets.
2. **New iOS-only package `Services/AppleSystemUI`** holds the UIKit implementations: `UIActivityViewController`, `UIDocumentPickerViewController` for export and open, `UIDocumentBrowserViewController` with its filename and overwrite alerts, and the popover. Integration registers it (`Container+SystemUI.swift`), and the root view puts it into the environment. The Android implementation (SAF, `ACTION_SEND` + FileProvider) comes later in KEEP-142/146.
3. **One share sheet (decided).** `ShareSheet`, which sits inside a SwiftUI `.sheet` on the Export, Import and Import issues screens, and `ActivityShareSheet`, which presents itself, become one implementation: the self-presenting `UIActivityViewController`, with the completed flag for `onComplete`. On those three screens the share UI becomes the native share sheet instead of one inside a SwiftUI sheet. That change is intended and is the one AC #3 exception.
4. **Popover:** CoreUI gets an `anchoredPopover(isPresented:canDismiss:onDismissAttempt:content:)` modifier backed by a seam. Its default is SwiftUI `.popover` + `presentationCompactAdaptation(.popover)`; it is not used on iOS because there a tap outside goes through to the screen underneath. iOS registers the UIKit `PopoverPresenter` (tap catcher) from AppleSystemUI. Android shows a sheet (KEEP-143/144).
5. **WindowSceneReader** stays in AppLock. AppLock is a UIWindow-based iOS service, not a feature package or CoreUI. `.appLockScene(...)` moves from AppUI's `AppRootView` into the app target (`KeepApp`, on the root view), so the scene reader is used only from the app target.
6. **Categories list (decided):** keep the UIKit list on iOS, because SwiftUI can't reorder whole sections on iOS 17/18. It stays in the Categories package, and `CategoriesListView.swift`, `SectionDragController.swift` and the `CategoriesListView(...)` call in `CategoriesScreen` go under `#if os(iOS)`. AC #1 is loosened to allow this one exception. KEEP-146 builds the Android list in the `#else` branch (SwiftUI `List` + `onMove`). Rejected: an iOS-only `CategoriesUIKit` target behind a protocol registered from Integration. It would have made several Categories types `package`, for a seam that has only one user.
7. **Lint:** a SwiftLint custom rule that forbids `UIViewRepresentable`/`UIViewControllerRepresentable` under `Features/`, `Core/` and `App/AppUI`, so AC #1 stays true. `Features/Categories/.../CategoriesListView.swift` is excluded by path, with a comment that points to ADR 0081.
8. **ADR 0081** "UIKit views behind platform seams", which also records the Categories exception. Rejected alternatives: `#if canImport(UIKit)` in place for the shared wrappers (what skip does now), the `CategoriesUIKit` target, SwiftUI `fileImporter`/`ShareLink` (stubbed on Android, and they lose Collaborate, export-by-move and the start folder), and Factory keys in CoreUI.

## Phases (each: build, unit tests of touched packages, commit)
1. CoreUI `SystemSheets` seam and modifiers, the AppleSystemUI package (share, export, open, browser), Integration registration and root injection. Migrate Export, SharedAccess and AppUI (DocumentRecovery) and delete the old wrappers. Add the package to the Xcode project if needed.
2. Popover seam; PeriodSwitcherControl uses it; PopoverPresenter moves to AppleSystemUI.
3. `.appLockScene` moves to KeepApp.
4. Categories: `#if os(iOS)` around the UIKit list, its drag controller and the call site.
5. Lint rule (run it on the codebase), ADR 0081, READMEs (CoreUI, Integration, AppleSystemUI, Categories: the iOS-only list), ios ARCHITECTURE/UI_STRUCTURE, rules table if needed.
6. Screenshots before/after, UI suites, draft PR, cloud_tests.

## Failure paths
- **Seam not injected** (a new root, or a preview): the button opens nothing. The default logs `Logger.fault` and hits `assertionFailure` in DEBUG. `ContainerRegistrationsTests` resolves the new key.
- **Share, export or open cancelled**: as today, nothing happens and the temp file is cleared through the existing `onComplete`/`clear*` callbacks.
- **Document browser:** a `templateProvider` throw or `failedToImportDocumentAt` closes the browser silently today. That stays, plus a `Logger.error` line (no new UI).
- **Security-scoped URLs and iCloud behaviour:** unchanged, because the same UIKit controllers are used.
- **Popover:** unchanged on iOS (same UIKit code).
- **App lock:** the scene must still be attached before the first frame. The UIView `didMoveToWindow` path is unchanged, and only the modifier's call site moves. AppLock screenshot and UI tests check it.

## Tests per AC
- **AC #1:** the new SwiftLint rule plus `grep -rn "UIViewRepresentable\|UIViewControllerRepresentable" ios/Packages/{Features,Core,App/AppUI}`, which must return only `CategoriesListView.swift`, inside `#if os(iOS)`.
- **AC #2:**
  - UI: ExportImportUITests (`testExportHappyPathOpensShareSheet` and the import flows), SharedAccessUITests (all), CategoriesUITests (`testWholeSectionReorderPersistsAcrossNavigation`, `testChildReordersWithinParent`, `testReorderModeToggle`, the swipe delete tests), the period popover tests in Overview/Transactions, AppLaunch and AppLock tests.
  - Unit: CoreUI (default `SystemSheets` logs and presents nothing), Integration `ContainerRegistrationsTests`.
  - Manual on the simulator: system pickers and browser (open, create, export to Files), which UI tests can't drive.
- **AC #3:** `fastlane screen_screenshots` light/dark for Categories, ExportTransactions, ImportTransactions, SharedAccess, DocumentRecovery, Overview, Transactions and AppLock, captured on `main` first and compared PNG by PNG. The share sheet itself isn't in any screenshot; if a capture shows it, the native presentation on Export and Import is the expected difference.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22: user decisions. (1) Categories: the UIKit list stays in Categories under #if os(iOS); AC #1 loosened for it; the Android list is KEEP-146. (2) ShareSheet and ActivityShareSheet merge into one native, self-presenting share sheet; the Export and Import share UI changes by design. KEEP-118 dropped from the dependencies: it isn't in the backlog, and whole-section and child reorder already shipped in CategoriesListView.

2026-12-22 implementation notes (deviations from the plan):
- One protocol for everything: CoreUI's `PlatformPresenters` (share, export, open, document browser, anchored popover) with `EnvironmentValues.platformPresenters`, not a separate `SystemSheets` plus a popover seam. Modifiers: `.shareFileSheet(fileURL:isPresented:)` and `.shareFileSheet(item:)`, `.exportFileSheet(item:)`, `.openDocumentSheet`, `.documentBrowserSheet`, internal `.anchoredPopover`.
- Phases 1 and 2 landed together: `PopoverPresenter` had to move with the other wrappers.
- The root is Integration's new `KeepRootView` (sets the presenters and `.appLockScene`); `KeepApp` only shows it. Not the app target as planned, because Integration already imports AppLock. AppUI no longer depends on AppLock.
- The document browser lost its creation path: the only caller had `allowsDocumentCreation: false`, so the file-name alert, `templateProvider`/`onCreated` and the strings `appui.new_file_name`/`_prompt` are gone. The Logger lines planned for `templateProvider`/`failedToImport` are moot. The open confirmation texts are passed in (`DocumentOpenConfirmation`), since AppleSystemUI has no strings.
- `DocumentOpenPicker` lost `directoryURL`: every caller passed nil.
- No unit test for the default presenters: it's a private SwiftUI view that needs a host to run. It logs a fault and resets the binding. Covered instead by `ContainerRegistrationsTests` (key resolves, and is `ApplePlatformPresenters` on iOS).
- Module graph: new kind `platform-ui` (`AppleSystemUI`, Core only, imported by Integration only), with 3 tests in `scripts/tests/test_check_module_graph.py`.

**2026-12-23, rebased onto skip** (user's request, once KEEP-196 merged into skip as PR #20): the branch now sits on origin/skip f40ad029 and its PR targets skip (label skip-branch, set on main by 98f6013b). Conflicts resolved:
- ADR number: skip already has ADR 0081 (Apple-only APIs behind seams, KEEP-137), so this task's ADR is now **0082** and every reference this task added points there. The plan above still says 0081.
- CoreUI builds for Android on skip (KEEP-132). skip's own `anchoredPopover` (View+PlatformCompat) is folded into the presenter one: on Android the default presenters show the popover as a sheet at medium/large height, as skip did. The document-picker methods and modifiers sit under `#if canImport(UniformTypeIdentifiers)` (AppUI and SharedAccess don't build for Android yet), the fault log under `#if canImport(os)`. The presenter modifier and the missing-presenter view are internal, not private: Skip can't bridge private views.
- The screens use skip's `keepDocumentType` (UTType.document(identifier:fileExtension:)) instead of the removed `UTType.keepDocument`. skip's `#if canImport(UIKit)` on the moved wrappers is dropped: AppleSystemUI is iOS-only.
- `android/scripts/build.sh` builds the APK with these changes. CI doesn't run on PRs into skip, so `fastlane affected_tests` replaces `cloud_tests`.

**Screenshots (AC #3), 2026-12-23:** light/dark of Categories, ExportTransactions, ImportTransactions, SharedAccess, DocumentRecovery, Overview, Transactions and AppLock, 138 per side, baseline from origin/skip f40ad029 in a temporary worktree. The content matches. The differences are a run-to-run scroll offset on Settings (AppLock), the fixture's "Last change" time on Shared access, and the home indicator, which the branch's simulator didn't draw. On the baseline's simulator the branch's DocumentRecovery set is pixel-identical to the baseline, home indicator included. The share sheets themselves aren't in any screenshot suite.

2026-12-23 checks before review:
- PR https://github.com/vpogorelskiy/Keep/pull/21 (into skip). No CI there, so `fastlane affected_tests run:true` ran locally. It selects everything because Keep/ changed. Unit tests: 2,958 passed, 0 failed, 3 skipped.
- The lane also flags the Home, AppIntents and DesignSystemGallery UI suites, only because Keep/, CoreUI and AppUI are project-wide. None covers a flow this task changed, and per ADR 0063 they weren't run without the user's go-ahead. The suites for the edited features (ExportImport, SharedAccess, Categories, the Transactions popover, AppLaunch) passed earlier.
- AC #2, system pickers: temporary UI tests (not committed) opened each one on this branch and on an origin/skip baseline worktree, with screenshots compared: the join-a-space open picker (opens and cancels), the Share Space export picker (Save to On My iPhone), and the recovery screen's 'Open Another File' document browser and 'Save to New iCloud File' export picker. They match skip. The browser takes over 4 s to load the first time, on both. One capture of the recovery export picker was laid out under the status bar; a second run was normal, so it was a glitch while the remote view was still loading. Picking a file and finishing a save weren't driven: those run in the system's remote view, and the delegate code is unchanged apart from the move.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
**What changed.** The UIKit representables are out of CoreUI, AppUI and the feature packages (except the Categories list), so the shared UI can build for Android.
- CoreUI has a `PlatformPresenters` seam: a protocol plus `EnvironmentValues.platformPresenters`, with one-line modifiers `.shareFileSheet`, `.exportFileSheet`, `.openDocumentSheet`, `.documentBrowserSheet` and `anchoredPopover`. Without an implementation it logs a fault and shows nothing, except the popover, which falls back to SwiftUI's own (a sheet on Android).
- The new iOS-only package `Services/AppleSystemUI` holds the UIKit implementations: the share sheet, the export and open pickers, the document browser and the popover tap catcher. Only Integration imports it, and `KeepRootView` sets it in the environment.
- `ShareSheet` and `ActivityShareSheet` are merged into one native share sheet, so Export, Import and Import issues now show the system sheet directly (decided).
- `.appLockScene` moved to Integration's root view.
- The UIKit Categories list stays under `#if os(iOS)`; KEEP-146 builds the Android list.
- The SwiftLint rule `uikit_representable_in_shared_ui` keeps AC #1 true, and `check_module_graph.py` knows the `platform-ui` kind.
- Docs: ADR 0082 (renumbered from 0081 when rebasing onto skip), ARCHITECTURE.md and the READMEs.

**Why.** UIKit views don't exist on Android (Skip). A seam keeps the iOS behaviour exactly, including iCloud Collaborate, export-by-move and the browser's confirmation, while Android gets its own implementations later (KEEP-142/146).

**Verified.**
- Builds: `fastlane build` and the Android APK (`android/scripts/build.sh`).
- Lint and the module-graph check pass.
- Unit tests: affected_tests, 2,958 passed and 0 failed.
- UI suites for the edited flows pass.
- Screenshots: 138 light/dark captures of 8 screens match skip.
- Every system picker opens as on skip, checked with temporary UI tests.

**Follow-ups.**
- Android presenters (SAF, an ACTION_SEND intent) come with the Android screens (KEEP-142/146), and the Android pickers need methods without `UTType`.
- The Home, AppIntents and DesignSystemGallery UI suites, which the lane flags as project-wide, weren't run.
<!-- SECTION:FINAL_SUMMARY:END -->
