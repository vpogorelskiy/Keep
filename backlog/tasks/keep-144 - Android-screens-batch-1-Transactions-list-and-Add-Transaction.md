---
id: KEEP-144
title: 'Android screens, batch 1: Transactions list and Add Transaction'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-28T17:55:00Z'
labels:
  - android
  - skip
  - transactions
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-134
  - KEEP-143
  - KEEP-140
type: feature
project: android
ordinal: 21000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The Transactions tab and the Add Transaction flow work on Android against real storage. They share the SwiftUI views and view models with iOS and use `#if os(Android)` only where SkipUI has gaps.

### Scope
- **Make Transactions build under Skip** (skip.yml, plugin). Its view models are Combine-free after KEEP-134.
- **Transactions list:** day sections, the summary bar, search (`.searchable` is partial), drafts. Swipe actions are replaced by the pattern KEEP-143 decided. Paging works if KEEP-093/KEEP-112 have landed.
- **Add Transaction:** amount keypad, category, account and tag pickers, date, note, split. Multi-detent sheets become what KEEP-143 decided, and the keyboard safe area is handled explicitly.
- **Accessibility identifiers** stay the same, so they become Compose test tags for KEEP-151.
- **Gaps:** keep `#if os(Android)` blocks small. If the same workaround is needed in several places, it goes into a CoreUI modifier.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android the user can browse, search and open transactions and add, edit, split and delete one; the data is in the .wg file afterwards
- [ ] #2 Android light/dark screenshots of the list and the form match the KEEP-143 Penpot boards
- [ ] #3 iOS behavior and screenshots of these screens are unchanged; the iOS UI suites pass
- [ ] #4 Workarounds for SkipUI gaps live in shared CoreUI modifiers where they repeat; the notes list them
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
2026-12-22 (KEEP-113 go, ADR 0080): Also: a Material date range picker replaces the custom-period popover (KEEP-132 gap); the app calendar's first weekday must reach it; set a detent on the sheet.
<!-- SECTION:NOTES:END -->
