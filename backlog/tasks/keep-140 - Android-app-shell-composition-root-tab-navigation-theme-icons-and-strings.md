---
id: KEEP-140
title: 'Android app shell: composition root, tab navigation, theme, icons and strings'
status: To Do
assignee: []
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-22T07:35:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-139
  - KEEP-115
  - KEEP-126
references:
  - design/tokens.json
  - ios/doc/decisions/0019-explicit-startup-applaunchtasks.md
type: feature
project: android
ordinal: 18000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
An Android app that starts, opens a local space (SQLite + Automerge file in app storage) and shows the tab bar with placeholder or ported tabs. It uses the shared composition, colors, glyphs and strings.

### Scope
1. **Composition root:** Integration (KEEP-119) gets Android registrations behind `#if os(Android)`: storage, the logging, connectivity and scheduler seams (KEEP-137), a no-op analytics service until KEEP-148. Plus a launch sequence matching `AppLaunchTasks` (ADR 0019).
2. **Space bootstrapping:** create or open a local `.wg` file in app storage, hydrate SQLite from it, and write changes back through the sync-document core. Picking a shared file comes in KEEP-142.
3. **Navigation:** the tab bar (Home, Transactions, Add, Budget, Overview) under SkipFuseUI or a Material `NavigationBar`, per the KEEP-132 findings, plus the per-tab routers.
4. **Theme:** Palette colorsets fixed for Skip (floating-point input method, Universal values), driven from the Penpot token export (`design/tokens.json`); light and dark.
5. **Glyphs:** the KEEP-115 manifest generates Android vectors, and the `Image(icon:)` helper (KEEP-126) resolves them on Android. The catalogue PNG icons load from the module assets.
6. **Strings:** the per-package `Localizable.xcstrings` load through `Bundle.module` on Android. Verify plurals and the app-language setting; record the gaps.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The Android app cold-starts on the emulator, creates or opens a local space and shows the tab bar with the Phosphor glyphs
- [ ] #2 A transaction written through the shared storage on Android survives an app restart (SQLite and the .wg file agree)
- [ ] #3 Colors match the Penpot tokens in light and dark; screenshots are in the notes
- [ ] #4 Localized strings, including plurals, show in English and one other app language, or the gaps are recorded with a fix
- [ ] #5 fastlane build and test_all stay green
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
2026-12-22 (KEEP-113 go, ADR 0080): Also: an Android plural helper over android.icu.text.MessageFormat (plural strings print their ICU format, KEEP-132); check that the catalogue icon license covers Android.
<!-- SECTION:NOTES:END -->
