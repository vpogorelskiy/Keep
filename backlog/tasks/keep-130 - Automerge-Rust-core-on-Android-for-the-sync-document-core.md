---
id: KEEP-130
title: Automerge Rust core on Android for the sync-document core
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-21T09:53:00Z'
labels:
  - android
  - skip
  - skip-branch
  - sync
milestone: m-8
dependencies:
  - KEEP-129
  - KEEP-127
references:
  - https://github.com/automerge/automerge-swift
  - https://github.com/automerge/automerge-java
  - docs/contracts/sync-document.md
  - >-
    backlog/drafts/draft-028 -
    Share-the-Automerge-sync-layer-upstream-to-automerge-swift-write-up-the-format-extract-later.md
type: spike
project: android
ordinal: 7000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces part of KEEP-113's AC #1 and #2). **Base branch:** `skip` (label `skip-branch`).

### Why
automerge-swift 0.7.2 ships its Rust core (UniFFI) only as an Apple xcframework (binaryTarget). Linux and wasi use a systemLibrary you build yourself, and Swift Package Index shows the Android build failing on every Swift version. Without Automerge on Android, Skip gives no shared sync document, which is its main benefit over Flutter.

### Approach (decide in the plan)
1. **Check upstream first:** see whether automerge-swift has gained Android support or has an open issue or PR for it. If not, open one and offer this work (ties in with DRAFT-028 step 1).
2. **Preferred:** cross-compile the UniFFI Rust core for `arm64-v8a` and `x86_64` (`cargo-ndk`), pinned to the core version automerge-swift 0.7.2 uses. Link it through the systemLibrary path in a fork or a local package. The repo already has a local build of `libuniffi_automerge.a` under `AutomergeStore/build/` (ignored by git).
3. **Fallback:** automerge-java (`org.automerge:automerge`, JNI) through a Kotlin bridge. This means rewriting the document code, so record the estimate rather than doing it.

### Scope
The document-core package from KEEP-127 builds and tests on Android. The script and the prebuilt libraries' location (built in CI or committed as binaries; decide in the plan) are documented in `android/README.md`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A reproducible script builds the Automerge core for the Android ABIs, pinned to the Rust core version used by the iOS app's automerge-swift
- [ ] #2 The sync-document core package (KEEP-127) builds for Android with it
- [ ] #3 Its tests, including the sync-document contract vectors, pass on an emulator with skip android test
- [ ] #4 A .wg fixture written by iOS is read on Android, and a file changed on Android merges back on iOS (round-trip test)
- [ ] #5 The notes record the approach chosen, fork or upstream status, the maintenance cost and the library size per ABI
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
