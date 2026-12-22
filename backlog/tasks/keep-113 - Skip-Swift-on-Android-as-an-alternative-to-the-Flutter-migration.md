---
id: KEEP-113
title: Skip (Swift on Android) as an alternative to the Flutter migration
status: In Review
assignee:
  - '@claude'
created_date: '2026-11-19T13:25:00Z'
updated_date: '2026-12-22T07:35:00Z'
labels:
  - tech
  - android
  - idea
milestone: m-6
dependencies:
  - KEEP-130
  - KEEP-131
  - KEEP-132
references:
  - backlog/tasks/keep-046 - Flutter-migration.md
  - docs/contracts/sync-document.md
  - ios/doc/decisions/0013-single-file-automerge-sync.md
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - https://skip.dev/docs/modes/
  - backlog/tasks/keep-154 - Google-Drive-support-for-the-shared-file.md
  - https://github.com/vpogorelskiy/Keep/pull/12
type: spike
project: android
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Research (2026-11-19) on building the Android app with Skip (https://skip.dev/docs/) on the existing iOS codebase, as an alternative to the Flutter rewrite in KEEP-046.

### Verdict
- **Feasible, but only with Skip Fuse.** Fuse compiles Swift natively for Android with the Swift SDK for Android (Swift 6.3+). Skip Lite transpiles Swift to Kotlin and leaves out any SwiftPM package that has no `Skip/skip.yml`, which rules out GRDB, automerge-swift and Factory.
- **Main benefit: one implementation of the sync document.** DocumentSchema, tombstones, Amount and OccurrenceID would run as the same Swift code on both platforms, so the iOS and Android readers of the `.wg` file can't drift apart (docs/contracts/sync-document.md). The Flutter plan reimplements the schema in Dart.
- **The iOS app stays as it is.** Skip adds nothing to the iOS build (SkipZero), and Skip can be dropped later. It is free and open source (MPL-2.0).
- **The work is in three places:** the native storage dependencies, Combine, and every platform integration.

### Possible blockers (check first)
- **automerge-swift 0.7.2:** its Rust core ships only as an Apple xcframework (binaryTarget). Linux/wasi use a systemLibrary you build yourself. Swift Package Index shows the Android build failing on every Swift version. Options:
  - cross-compile the UniFFI Rust core for the Android ABIs and link it through the systemLibrary path (needs a fork or local package);
  - or use `org.automerge:automerge` (automerge-java, 0.0.x, JNI) through a Kotlin bridge, which means rewriting the document code.
- **GRDB 7.12:** 7.10 announced Android support, but Swift Package Index shows 7.12 failing on Android. The `GRDBSQLite` systemLibrary needs `sqlite3.h`/libsqlite3, which the Android NDK doesn't ship. Bundle our own SQLite (FTS5 must be on, for trigram search). Fallback: SkipSQL, which means rewriting SQLiteStore (~4.2k source lines, 6.4k test lines).
- **Combine:** Fuse doesn't have it. We have 155 `AnyPublisher` (including the CoreDomain repository protocols), 58 `.sink`, and 48 `ObservableObject` view models with 266 `@Published`. SkipModel offers `ObservableObject`/`@Published` with limited publishers (Failure must be `Never`); whether that works under Fuse needs checking. Likely path:
  - view models → `@Observable` (fine on iOS 17; changes the "No `@Observable` yet" rule in ios/AGENTS.md);
  - repository streams → `AsyncStream` or GRDB async observation;
  - OpenCombine as a stopgap.

### Ports mostly as-is
- **Pure logic, ~13k lines:** CoreDomain, SQLiteStore (once SQLite links), Storage, StorageApi, CSV, currencies, the regex voice parser, AppLockPolicy.
- **Concurrency:** async/await, the `SyncWriteGate` actor and `AsyncStream` work as they are, since Fuse is real Swift.
- **Factory:** pure Swift with no macros. Swift Package Index confirms Android builds only for 3.x, and we're on 2.5.3, so an upgrade may be needed.
- **Localization:** Skip reads per-package `Localizable.xcstrings` with `Bundle.module`. Plural support is unverified.
- **Unit tests:** ~44k lines of XCTest can run on Android with `skip android test`.
- **Module layout:** the app is already split into SwiftPM packages, which is what Skip recommends. Each package still needs the skipstone plugin, a `skip.yml`, and the Swift 6 toolchain (the manifests are on tools version 5.9 now).

### Needs Android-specific work
| Area | iOS today | Android with Skip |
|---|---|---|
| Sync and file access | `UIDocument` (`KeepDocument`), NSFileVersion conflict merge, ubiquity container, security-scoped bookmarks, document pickers and browser | No Skip module. Use the Storage Access Framework or Google Drive (DRAFT-010) behind a new seam in AutomergeStore. Drive needs ETag-conditional upload plus merge-retry. Needed for any framework. |
| Voice | `SFSpeechRecognizer` + AVAudioEngine; Foundation Models parsing | `android.speech.SpeechRecognizer` in Kotlin; regex parser only (Gemini Nano on some devices); the `Canvas` waveform isn't supported |
| Siri / App Intents | 4 intents, two-turn dialog (ADR 0036) | No equivalent. Product decision: app shortcuts, quick-settings tile, widget or share target |
| Purchases | StoreKit 2: consumable tips on the Support Keep sheet (ADR 0045), review prompt | SkipMarketplace (OpenIAP-style, wraps StoreKit and Play Billing). Tips are consumables: Play Billing must consume each purchase (which also acknowledges it) within 3 days or Google refunds it. Testing needs a Play test-track install |
| App lock | `LAContext` + separate `UIWindow` (ADR 0035) | androidx BiometricPrompt + full-screen Compose overlay; FLAG_SECURE for the app switcher |
| Analytics | Firebase iOS SDK (ObjC/C++/binary) | Doesn't build for Android. Use SkipFirebase or the Kotlin SDK behind `AnalyticsService` |
| Notifications | `UNCalendarNotificationTrigger` reminders, Siri drafts | SkipUI covers part of UserNotifications. Android also needs POST_NOTIFICATIONS and exact-alarm handling |
| Small items | `OSAllocatedUnfairLock`, `os.Logger`, CryptoKit SHA-1, NaturalLanguage lemmas, NWPathMonitor | NSLock, SkipFuse OSLog, swift-crypto (the contract's test vectors guard it), plain tokenization, ConnectivityManager |

### UI caveats (SkipUI → Jetpack Compose / Material 3)
- **Not supported:** `.swipeActions` ×8, `.safeAreaInset` ×9, `matchedGeometryEffect`, `Canvas`, Swift Charts (2 files in Overview; use a Compose chart library through `ComposeView`), `.glassEffect`.
- **Partial:** `.contextMenu`, `.searchable`.
  - `.presentationDetents` ×13: Android picks one detent and can't resize between several.
  - The keyboard safe area is ignored; springs are approximated.
  - `ShareLink` shares only text or URLs, so sharing a `.wg` file needs a native Android share.
- **UIKit representables (7) don't work on Android:** share sheets, document pickers and browser, CategoriesListView with UIKit drag, WindowSceneReader. Each needs a SwiftUI or Android replacement.
- **SF Symbols:** 117 `Image(systemName:)`, 110 `Label(systemImage:)`, ~270 `Icons.*` names. Skip maps only a small set to Material icons; the rest need SVGs in the module xcassets. The SF Symbols license limits the symbols to Apple platforms (verify), so plan a Material Symbols equivalent per `Icons.*` constant.
- **Colors and icons:** colorsets must use the "Floating point (0.0–1.0)" input method, and only "Universal" values are read; check the Penpot token export. The 487 colorful PNG icons should work from the module catalog.
- **Look:** the result is a Material app, not a copy of the iOS design. It needs its own design review against Penpot.
- **UI tests:** the 46 XCUITest files don't run on Android. The 329 accessibility identifiers become Compose test tags, but Android needs its own end-to-end tests (Compose tests or Maestro).

### Costs of Skip itself
- **App size:** Fuse adds ~60 MB (Swift runtime, Foundation, ICU) plus Compose.
- **Build and debug:** builds are slower, and Swift breakpoints don't work in Android Studio.
- **No standalone Android codebase** if we drop Fuse.
- **Small vendor:** we depend on Skip's roadmap. Skip says Fuse is stable and used in production.
- **Requirements:** Android 9 (API 28) minimum; macOS 15 and Xcode 16.4+.
- **Repo setup:** Skip's layout (`Darwin/` + `Android/` + `Skip.env`) must be fitted next to the current `ios/` Xcode project and Fastlane lanes, adding an `android/` Gradle project.

### Skip vs Flutter (KEEP-046)
Both need a Rust Automerge build for Android and new Android code for sync, voice, purchases and app lock.
- **Skip:** iOS untouched; domain, storage and schema shared; Android UI is a SwiftUI subset with gaps; +60 MB.
- **Flutter:** both apps rewritten; the schema reimplemented in Dart, kept in line by tests on both sides; full UI control.

### Sources
- Skip docs: modes, FAQ, porting, platformcustomization, dependencies, project-types, skip-fuse-ui, skip-model, skip-marketplace (https://skip.dev/docs/).
- SkipUI support table: https://github.com/skiptools/skip-ui/blob/main/README.md
- Swift Package Index build pages for automerge-swift, GRDB.swift and Factory.
- GRDB 7.10 announcement: https://forums.swift.org/t/grdb-v7-10-0-android-linux-windows-and-sqlcipher-swiftpm/84754
- automerge-java: https://github.com/automerge/automerge-java
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The spike tasks are done (KEEP-128 Combine pilot, KEEP-129 shell, KEEP-130 Automerge on Android, KEEP-131 GRDB on Android, KEEP-132 Transactions list under SkipFuseUI) and their findings are summarized in the notes: blockers, workarounds, APK size, build times, the Material look
- [x] #2 A go/no-go decision against KEEP-046 (Flutter) is written up as an ADR in ios/doc/decisions/, with the rejected alternative and the open risks; it also decides whether the shared packages move out of ios/Packages
- [x] #3 On go: KEEP-046 is archived and the remaining m-8 tasks are re-estimated from the spike numbers. On no-go: the Skip-only m-8 tasks are archived, the framework-neutral ones (KEEP-125, KEEP-127) stay, and the `skip` branch is deleted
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
Docs-only decision task: no code changes. Product/architecture decision, so the user approves this plan first.

## Phases
1. **Collect the evidence (AC #1).** Read the final summaries and notes of KEEP-128..132 plus ADRs 0073, 0074, 0075, 0078 and the android/ README on `origin/skip` (the spike code lives there, not on main). Append one "Spike findings" section to this task's notes with numbers per spike: blockers hit and workarounds (Automerge Rust core, GRDB/SQLite, Combine pilot, Fuse shell), APK size (release APK 515 MB unstripped, 3 ABIs, KEEP-191; stripped per-ABI sizes; +4.9 MB SQLite), build and test times, the Material look of the Transactions list (screenshots from KEEP-132), and the remaining Combine migration estimate from KEEP-128 (122 streams, 60 VMs, 88 test files). Missing numbers (e.g. clean-build time, stripped APK size) are measured on the `skip` branch, not guessed.
2. **(Dropped by the user, 2026-12-22: no Flutter comparison; the decision is Go.)** Was: compare against KEEP-046 (Flutter). Reread KEEP-046's plan and estimate. Score both options on the product principles in AGENTS.md (privacy, free, cross-platform file format, provider-agnostic sync), single implementation of the sync document, iOS risk (iOS is untouched under Skip), effort and calendar time, APK size, UI quality/control, vendor risk (Skip), and what each leaves unresolved.
3. **Write the ADR** `ios/doc/decisions/0076-skip-go-no-go.md` (next number after 0075) in the repo's ADR format: decision, context with the spike numbers, rejected alternatives (Flutter rewrite; Kotlin-native bridge via automerge-java; Skip Lite; OpenCombine as the permanent Combine answer), open risks with a mitigation or owner each, and the answer to "do the shared packages move out of ios/Packages?" (recommendation: no move before KEEP-141 merges `skip` into `main`; the ADR states the target layout and cost). Add the ADR to the decisions README index. Update `ios/AGENTS.md` / ADR 0075 only where the decision changes what they say.
4. **Apply the decision to the backlog (AC #3), only after the user confirms go or no-go.**
   - Go: archive KEEP-046; re-estimate the remaining m-8 tasks (KEEP-133..154) from the spike numbers, noting the new estimate in each task; update the m-6/m-8 milestone descriptions.
   - No-go: archive the Skip-only m-8 tasks, keep the framework-neutral ones (KEEP-125, KEEP-127), delete the `skip` branch (needs the user's explicit go: destructive and outward-facing), retire ADR 0075 with a superseding note.
   All backlog edits go through the MCP/CLI.
5. **Finish:** check the ACs, write the final summary, set In Review, mark the PR ready.

## Decision to make (my provisional recommendation, to confirm in phases 1-2)
**Go**, if phase 1 confirms what the notes show so far: Automerge, GRDB/FTS5 and the Transactions list all run on Android with unchanged iOS code, and the open items are bounded (Combine migration is mechanical and sized in KEEP-128; APK size is fixable by stripping and ABI splits, KEEP-191). The deciding factor is one Swift implementation of the sync document instead of a Dart reimplementation. The ADR is not final until you confirm after seeing the numbers.

## Failure paths
n/a (docs and backlog changes only). The one risky step is a no-go cleanup (deleting the `skip` branch); it is gated on your explicit go.

## Tests per AC
- AC #1: every number in the notes cites its source task/ADR/measurement; any figure I measure myself is recorded with the command and date. Check: the notes section lists all five spikes with blockers, workarounds, APK size, build times, Material look.
- AC #2: the ADR has Decision, Alternatives (Flutter at least), Risks and the package-location answer; the ADR README index lists it; `python3 -I scripts/check_backlog_task.py` passes at the end.
- AC #3: `backlog task list --plain` shows the archived/kept tasks match the decision; (no-go only) `git ls-remote origin skip` shows the branch gone.
- DoD #1-#3 n/a (no code); #4 is the ADR plus the README index.

## Questions for you
1. OK to measure missing numbers (clean build time, stripped APK size) by building `skip` locally?
2. Is the Go recommendation the direction you want me to test, or should the ADR stay neutral until the numbers are in?

Revised 2026-12-22: user chose Go; Flutter appears only as a rejected alternative in the ADR (0080).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-01: split into tasks in milestone m-8 "Android app (Skip)". This task is now the go/no-go decision. The old ACs moved: #1/#2 → KEEP-129 (shell), KEEP-130 (Automerge), KEEP-131 (GRDB); #3 → KEEP-128 (Combine pilot, on main); #4 → KEEP-132 (Transactions list on fake repositories, possible once KEEP-120 is done); #5 stays here. Spike work goes on the `skip` integration branch (KEEP-124); platform-neutral prep goes on main (KEEP-125 toolchain, KEEP-126 Phosphor on iOS, KEEP-127 storage-provider seam). The module-graph refactor in m-7 (KEEP-120, KEEP-119) comes first: KEEP-120 lets screens build against fake repositories, and KEEP-119's Integration module is where Android picks its platform implementations.

2026-12-22: user decision: Go, no Flutter comparison. No code in this task. Decision: ADR 0080 (number after 0079 on `skip`).

## Spike findings (AC #1)
Sources: final summaries and notes of KEEP-128..132, 191, 192. No new measurements; all numbers are the spikes' own (emulator `sdk_gphone64_arm64`, API 34, Apple M1 Pro).

| Spike | Blocker | Workaround | Result |
|---|---|---|---|
| KEEP-128 Combine pilot | No Combine under Fuse | `@Observable` VMs + `AsyncStream` (ADR 0074); OpenCombine / CombineCompat (KEEP-192) as a stopgap | Tags on both; 532 tests pass; remaining: 122 streams, 73 sinks, 60 VMs, 88 test files |
| KEEP-129 shell | Skip layout next to `ios/` | `android/` Gradle project, `KEEP_ANDROID=1` manifests, ADR 0076 | CoreDomain 128/128 on Android; iOS binary unchanged |
| KEEP-130 Automerge | Rust core only as Apple XCFramework | 3-line patch of automerge-swift 0.7.2 + cargo-ndk, per-machine cache (ADR 0077) | 118 tests + cross-platform round trip; +5.6 MB stripped arm64; first core build 75 s, cached 0.16 s |
| KEEP-131 GRDB | No SQLite to link | Manifest-only GRDB patch compiling SQLite 3.55.0 with FTS5 (ADR 0078) | 370 tests, 0 failures; +4.9 MB stripped arm64; no SkipSQL needed |
| KEEP-132 Transactions list | SkipUI gaps | `SkipUIFallbacks.swift` stand-ins, Material Symbols (ADR 0079) | Runs on in-memory data; cold start 260 ms; 10k rows 2.6% janky; plural strings print ICU format (open) |

- **APK size:** 545 MB as built → 181 MB after KEEP-191 (stripped, two ABIs, symbols outside the APK); arm64-only about 109 MB (about 53 MB deflated); `lib_FoundationICU.so` 40 MB per ABI.
- **Build times:** debug 28 s, 51 s after a one-line change; release from a debug-only tree 9 min.
- **Material look (KEEP-132, screenshots in `backlog/docs/keep-132/`):** layout stays close to iOS because the screen draws its own cards; Material appears in the app bar, Roboto, the period dropdown, sheets, search field and flat swipe actions.
- **Not verified:** a real device, TalkBack, armeabi-v7a and x86_64 runtime.

## Re-estimate of the m-8 tasks (AC #3), from the spike numbers
- KEEP-133 (streams): M-L. CoreDomain 13 streams, SQLiteStore 14 (L, 14 test files), AutomergeStore 3, Integration 18. Keep `ObservedQuery` with its own value and `AsyncStream` (ADR 0074), `ValueObservation.values(in:)` only for `observePage` / `observeSummary`. CoreUtilities' own `AsyncPublisher` and `Publisher.values` go (check the two `AsyncPublisher(…)` uses first).
- KEEP-134: XL (Transactions) + L (Recurring) + S (VoiceInput). Combined streams: decide swift-async-algorithms vs several `.task`s before starting.
- KEEP-135: M + M + M + M + S. KEEP-136: L (AppUI) + M×4 + S×9; also covers IntroGuide, Help, DevTools, Analytics.
- Test doubles and tests cost more than the VMs: plan by test-file count.
- KEEP-139: add the Automerge core build/cache (`build-automerge.sh --key`), CoreUtilities tests and CurrencyFormatter on Android.
- KEEP-140: Android plural helper over `android.icu.text.MessageFormat`; verify the catalogue icon license on Android.
- KEEP-143/144: a Material date range picker for the custom period; set a sheet detent.
- KEEP-152: AAB per-ABI size budget starts from 109 MB arm64; try a smaller ICU data file; upload `native-debug-symbols.zip`.
- KEEP-141: also moves ADRs 0076..0079.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Decided Go: the Android app is built with Skip Fuse on the shared Swift packages (ADR 0080, which also records the rejected alternatives, the open risks and that the packages stay in ios/Packages). The spike findings (blockers, workarounds, APK size, build times, Material look) are in the notes. KEEP-046 (Flutter) is archived and the m-8 tasks KEEP-133, 134, 135, 136, 139, 140, 141, 144 and 152 carry their re-estimate from the spike numbers. Docs and backlog only: no code, so DoD 1 to 3 are n/a. Verified by reading the spikes' final summaries; no new measurements (emulator numbers only, no real device). Follow-ups: the open risks in ADR 0080 are tracked in the m-8 tasks.
<!-- SECTION:FINAL_SUMMARY:END -->
