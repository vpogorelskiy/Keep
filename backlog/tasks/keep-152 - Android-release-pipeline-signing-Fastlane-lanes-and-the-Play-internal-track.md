---
id: KEEP-152
title: 'Android release pipeline: signing, Fastlane lanes and the Play internal track'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-28T13:00:00Z'
labels:
  - android
  - skip
  - release
  - skip-branch
milestone: m-8
dependencies: []
references:
  - https://docs.fastlane.tools/actions/supply/
  - https://support.google.com/googleplay/android-developer/answer/9842756
  - https://github.com/vpogorelskiy/Keep/pull/27
type: task
project: android
ordinal: 30000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
One command builds a signed Android App Bundle and uploads it to the Google Play internal testing track, as `ios/` does for TestFlight.

### Scope
- **Play Console:** create the app (package name decided in the plan), app signing by Google Play, an upload key stored outside the repo (Keychain or CI secret), and the internal testing track with testers.
- **Fastlane:** in `android/fastlane` (or shared lanes): `build` (AAB), `test`, `beta` (upload with `supply`), and versioning derived from the iOS version and build numbers or independent (decide).
- **App size budget:** record the AAB and per-ABI install sizes (Skip Fuse adds ~60 MB); fail the lane if a set budget is exceeded.
- **Store listing basics** needed for internal testing: title, short description, privacy policy URL, Data safety form (from KEEP-148), content rating.
- **Docs:** `android/README.md` and `android/AGENTS.md`, release section.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A Fastlane lane builds a signed AAB and uploads it to the Play internal track; a tester installs it from Play
- [x] #2 No signing secret is committed; where the keys live is documented
- [x] #3 The notes record the AAB and per-ABI install sizes, and the lane checks a size budget
- [x] #4 android/README.md and android/AGENTS.md describe the release steps
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
## Decisions to approve
1. **Application id:** `com.vpogorelskiy.keep` (already in `Skip.env`, same as iOS). Permanent after the first upload.
2. **Version:** independent of iOS. `versionName` is `MARKETING_VERSION` in `android/Skip.env` (stays 0.0.1 for now). `versionCode` is reserved per upload: highest code on any Play track, last reservation on this Mac and `Skip.env`, plus 1 (as ADR 0043 does for iOS), passed to Gradle without editing the file.
3. **Signing:** Play App Signing holds the app key. The upload keystore and the service-account JSON live in `~/.config/keep/android/` (mode 0600); the keystore password is in the macOS Keychain. No CI secret: uploads run on this Mac only.
4. **Size budget:** per ABI, uncompressed install size and compressed download size, without the debug symbols. Limit = first measured value + 10% (about 120 MB arm64 install).
5. **Store listing:** only what internal testing needs. Google exempts apps that are only on internal testing from the Data safety form, so it waits for KEEP-148. Title, short description and privacy policy URL are filled in by hand if the console asks. This narrows the task's scope line.

## Steps
1. `build.gradle.kts`: release signing from the env the lane sets (today's `keystore.properties` and debug fallback stay for emulator builds); `versionCode` override from the env.
2. `android/fastlane` (`Fastfile`, `Appfile`) and `android/Gemfile`, run from `android/`. Lanes:
   - `build`: signed `bundleRelease` through `scripts/build.sh`, then the checks: signed with the upload key (not debug), versionCode, targetSdk >= 36, 16 KB alignment, size budget.
   - `test`: `scripts/test.sh` for CoreDomain, SQLiteStore and AutomergeStore on a running emulator. CI stays with KEEP-139.
   - `beta`: clean tree, reserve versionCode, `build`, upload the AAB and native symbols with `supply` to the internal track, keep the symbols zip outside the repo, tag `android/<version>+<code>`.
3. A size script (Python, standard library; bundletool for download size) with its budget file and unit tests.
4. Manual Play Console steps, written as a checklist in `android/README.md` (the user does them): developer account, create the app, service account and its permission, tester list, **first AAB upload by hand** (the API can't do it). While the app is still a draft the lane may need `release_status: draft`; check on the first upload.
5. Docs: release sections in `android/README.md` and `android/AGENTS.md`; an ADR for decisions 1-4 with rejected alternatives.

## Failure paths
All are lane output on the developer's Mac; no app code or UI changes, so no `Logger`/`trackError`.
- Missing keystore, Keychain password or service-account JSON: stop before the build and name what's missing. `beta` never falls back to the debug key.
- Dirty tree: stop before reserving a number.
- Play API unreachable or unauthorized while reading version codes: stop; don't guess a number.
- Over size budget, wrong signature, alignment or targetSdk: stop before upload, print the values.
- Upload fails: no tag; the reserved number is skipped.
- Upload succeeds but tagging fails: say so and print the tag command.
- No emulator for `test`: stop with the start command.

## Tests per AC
- AC 1: `bundle exec fastlane beta` succeeds; the user installs from the internal testing link on a real phone and confirms.
- AC 2: `git ls-files` and the diff hold no keystore, password or JSON; ignore rules added; README says where each key lives. Missing-secret run shows the clear error.
- AC 3: unit tests for the size script (under, over, missing ABI); a run with a lowered budget fails; measured AAB and per-ABI sizes go into the notes.
- AC 4: the README and AGENTS.md sections, commands run as written.

## Not in this task
Smaller ICU data file (follow-up draft, needs approval), real launcher icon (today Skip's smiley placeholder), CI (KEEP-139).
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Size budget starts from KEEP-132/191: about 109 MB arm64, 181 MB for two ABIs; try a smaller ICU data file (lib_FoundationICU.so 40 MB per ABI); upload native-debug-symbols.zip with the bundle.

2026-12-28: plan approved by the user; everything that needs no Play Console app is implemented (ADR 0084). Merged origin/skip first (KEEP-139).

Sizes of the signed release bundle (MB = 1,000,000 bytes): arm64-v8a 108.2 install / 39.9 download, armeabi-v7a 101.8 / 39.6; the .aab is 117 MB with symbols. Budget in android/size-budget.json: +10% (119/44 and 112/44).

Deviations from the plan:
- The native symbols aren't uploaded separately: they are in the bundle (BUNDLE-METADATA, checked). The zip is copied to ~/Library/Application Support/Keep/android-symbols/ before the upload.
- `beta` pushes its tag, as the iOS release does.
- `test` runs CI's four packages (KEEP-139), CoreUtilities included.
- The version code floor reads every bundle and track of the app in Play, custom tracks too.

Verified: `fastlane build` signs with the upload key and passes all checks; a KEEP_VERSION_CODE of 7 reached the manifest; the checker rejects the debug-signed baseline, a wrong version code and a lowered budget; the keystore password is in no log; missing key, dirty tree and no device stop with their messages; the app from the signed bundle starts on an API 34 emulator (bundletool signs those APKs with the debug key).

Open until the Play developer account is ready (AC 1): create the app, give the service account access, upload the first bundle by hand, run `beta`, install from Play. Steps: android/README.md → Play Console setup. The PR stays a draft until then.

`fastlane test` passes for all four packages. `beta` with the real service account: authentication works, Play answers "Package not found", nothing is reserved.
<!-- SECTION:NOTES:END -->
