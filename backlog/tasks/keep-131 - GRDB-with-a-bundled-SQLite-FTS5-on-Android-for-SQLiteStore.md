---
id: KEEP-131
title: GRDB with a bundled SQLite (FTS5) on Android for SQLiteStore
status: To Do
assignee: []
created_date: '2026-12-01T12:26:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-129
references:
  - >-
    https://forums.swift.org/t/grdb-v7-10-0-android-linux-windows-and-sqlcipher-swiftpm/84754
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - ios/Packages/Services/SQLiteStore/
  - https://skip.dev/docs/modules/skip-sql/
type: spike
project: android
ordinal: 8000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces part of KEEP-113's AC #1 and #2). **Base branch:** `skip` (label `skip-branch`).

### Why
GRDB 7.10 announced Android support, but Swift Package Index shows 7.12 failing on Android. Its `GRDBSQLite` systemLibrary needs `sqlite3.h` and libsqlite3, which the NDK doesn't ship. The local store (ADR 0039, about 4.4k source lines and 6.4k test lines) also needs FTS5 with the trigram tokenizer for search.

### Scope
1. Find the supported way to build GRDB on Android: the 7.10 announcement, a custom SQLite build through SwiftPM, or GRDB's SQLCipher setup. Bundle SQLite with FTS5 enabled.
2. Build SQLiteStore for Android and run its tests on the emulator.
3. **If GRDB can't be made to work,** stop and estimate the fallback, a SkipSQL rewrite of SQLiteStore, in the notes. Don't do the rewrite here.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 SQLiteStore builds for Android, linking a bundled SQLite with FTS5 and the trigram tokenizer
- [ ] #2 SQLiteStore's tests pass on an emulator with skip android test, including the full-text search tests
- [ ] #3 The notes record the GRDB version, how SQLite is bundled, the library size and, if GRDB failed, the SkipSQL fallback estimate
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
