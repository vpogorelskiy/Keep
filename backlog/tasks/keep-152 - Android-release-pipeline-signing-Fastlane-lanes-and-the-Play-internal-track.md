---
id: KEEP-152
title: 'Android release pipeline: signing, Fastlane lanes and the Play internal track'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-25T16:34:00Z'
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
- [ ] #2 No signing secret is committed; where the keys live is documented
- [ ] #3 The notes record the AAB and per-ABI install sizes, and the lane checks a size budget
- [ ] #4 android/README.md and android/AGENTS.md describe the release steps
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Size budget starts from KEEP-132/191: about 109 MB arm64, 181 MB for two ABIs; try a smaller ICU data file (lib_FoundationICU.so 40 MB per ABI); upload native-debug-symbols.zip with the bundle.
<!-- SECTION:NOTES:END -->
