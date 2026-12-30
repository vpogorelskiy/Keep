# 0080. The Android app is built with Skip Fuse on the shared Swift packages (2026-12-22)

Status: Accepted (KEEP-113). Replaces the Flutter plan (KEEP-046). Ends the spike phase of ADR 0075: the `skip` branch lives on until KEEP-141 merges it into `main`.
Amended by ADR 0087 (2026-12-30): the shared packages are in `shared/Packages`, not in `ios/Packages`.

**Decision:**
- **Go.** The Android app is Skip Fuse (Swift compiled natively for Android, SwiftUI on Jetpack Compose) on the same Swift packages as the iOS app. KEEP-046 (Flutter) is archived.
- **The shared packages stay in `ios/Packages`.** The Android shell in `android/` points at them by path. A move would rewrite every path in the Xcode project, Fastlane, Xcode Cloud filters, rules and ADRs, and buys nothing while the shell already builds them from there. Revisit only if a third consumer or a different ownership of the packages appears.
- **One implementation of the sync document.** DocumentSchema, tombstones, Amount and OccurrenceID are the same Swift code on both platforms (`docs/contracts/sync-document.md`); the cross-platform round-trip fixtures keep that true.
- The remaining work is the milestone m-8 tasks, re-estimated from the spike numbers (below).

**Why:** the spikes removed the three blockers listed in KEEP-113, with iOS unchanged:
- *Automerge (KEEP-130, ADR 0077):* upstream automerge-swift 0.7.2 with a 3-line patch and a cargo-ndk build of its Rust core runs on Android. 118 AutomergeStore tests pass, plus a round trip against `.keep` fixtures written by each platform. +5.6 MB stripped on arm64. A first core build takes 75 s, and it's cached per machine.
- *SQLite (KEEP-131, ADR 0078):* GRDB 7.12.0 with a bundled SQLite 3.55.0 (FTS5, trigram) through a manifest-only patch. 370 SQLiteStore tests pass on API 34. +4.9 MB stripped on arm64. No SkipSQL fallback is needed.
- *Combine (KEEP-128, ADR 0074, KEEP-192):* `@Observable` view models and `AsyncStream`s work on both platforms. OpenCombine and the CombineCompat package bridge the gap until KEEP-133 to 136 remove Combine.
- *UI (KEEP-132, ADR 0079):* the iOS Transactions list runs under SkipFuseUI, guarded rather than rewritten. Release build: cold start 260 ms, 10k rows with 2.6% janky frames (emulator, API 34). Material Symbols replace SF Symbols.
- *Size (KEEP-191):* the release APK went from 515 MB to 181 MB (arm64-v8a and armeabi-v7a, stripped, symbols outside the APK). About 109 MB for arm64 alone, about 53 MB compressed; `lib_FoundationICU.so` is 40 MB of that per ABI.

**Rejected alternatives:**
- *The Flutter rewrite (KEEP-046):* the user chose Skip. It would also reimplement the schema in Dart and keep it aligned with Swift by tests on both sides.
- *Skip Lite (Swift transpiled to Kotlin):* skips every SwiftPM package without a `skip.yml`, which rules out GRDB, automerge-swift and Factory.
- *automerge-java through a Kotlin bridge:* would mean rewriting the document code; the upstream Swift package builds with a small patch.
- *SkipSQL instead of GRDB:* rewriting SQLiteStore (about 4.2k source lines and 6.4k test lines) was the fallback; the bundled SQLite made it unnecessary.
- *OpenCombine as the permanent answer:* kept only as a stopgap; `@Observable` and `AsyncStream` are the target on both platforms.
- *Moving the shared packages out of `ios/Packages` now:* see above.

**Open risks** (each has a task):
- *Combine migration is the biggest block of work.* KEEP-128 counted 122 streams, 73 sinks, 60 view models and 88 test files. Transactions is XL, Recurring and AppUI are L. Test doubles and tests cost more than the view models. Combined streams (`CombineLatest`, `debounce`, `switchToLatest`) have no AsyncSequence equivalent: decide early between swift-async-algorithms and several `.task`s (KEEP-133 to 136).
- *SkipUI gaps.* Many accessibility modifiers are no-ops, so a TalkBack pass is needed before release; plural strings print their ICU format until an Android plural helper exists; the custom period popover is a sheet (KEEP-140, KEEP-143, KEEP-144).
- *Patches to upstream.* The automerge-swift and GRDB patches are carried by `android/scripts` and must be re-applied on each version bump (KEEP-139 adds the CI build and cache).
- *Measured on an emulator only.* Frame times, memory and start-up need a real mid-range phone; x86_64 and armeabi-v7a were only build-checked (KEEP-139, KEEP-152).
- *Build cost.* Debug builds take 28 to 51 s; a release build from a debug-only tree 9 min. Swift breakpoints don't work in Android Studio.
- *Size.* About 109 MB for arm64 is still large; a smaller ICU data file is a candidate (KEEP-152).
- *Skip is a small vendor.* The app depends on its roadmap; the iOS app doesn't (SkipZero adds nothing to the iOS build) and the Android shell can be dropped without touching iOS.
- *Licenses and Play rules:* check that the catalogue icons' license covers Android (KEEP-140); consume each tip purchase within 3 days (KEEP-153).
- *No CI on `skip`* until KEEP-139; the sync script only builds the iOS app (ADR 0075).

**Consequence:**
- KEEP-046 is archived. The m-8 tasks carry their re-estimate in a note (KEEP-113's notes list them).
- New view models are `@Observable` (ADR 0074, already in `ios/AGENTS.md`); existing ones follow in KEEP-134 to 136.
- The Android shell, scripts and ADRs 0076 to 0079 reach `main` with KEEP-141.
