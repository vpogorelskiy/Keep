---
id: KEEP-202
title: 'Android: add and edit favorites form'
status: To Do
assignee: []
created_date: '2026-12-28T18:55:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-144
  - KEEP-145
type: feature
project: android
ordinal: 142000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: the Add Favorite and Edit Favorite forms work on Android, sharing AddFavoriteScreen and AddFavoriteViewModel with iOS.

Why: split from KEEP-145 (user, 2026-12-28). The form has Add Transaction's keypad, account, category and tag pickers, which KEEP-144 brings to Android. Until then New Favorite and Edit open a placeholder sheet there.

Scope: remove the form's exclusion from the Android block of Features/Favorites/Package.swift, wire the pickers and sheets in android/Sources/Keep, and replace the placeholder.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On Android a favorite can be added, edited and deleted from Home and All favorites, and is still there after a restart
- [ ] #2 Saving a transaction as a favorite works on Android if KEEP-144 offers it, or the gap is recorded
- [ ] #3 Light and dark Android screenshots of the form follow design/android.md; iOS screenshots and UI tests of the form are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
