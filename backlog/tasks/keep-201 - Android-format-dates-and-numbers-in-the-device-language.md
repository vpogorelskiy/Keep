---
id: KEEP-201
title: 'Android: format dates and numbers in the device language'
status: To Do
assignee: []
created_date: '2026-12-28T17:27:00Z'
updated_date: '2026-12-28T17:28:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-140
type: feature
project: android
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: month names, dates and amounts follow the device (or per-app) language and region on Android.

Why: found in KEEP-140. Swift's Locale.current is en_001 on Android whatever the device language is, so translated screens show English month names and number formats. KEEP-140 fixed only the default currency, by reading the Java system locale (android/Sources/Keep/Startup/DeviceLocale.swift).

Also check: Calendar in the environment (\.calendar) is unavailable on Android, so first weekday and calendar may need the same treatment.

Related: KEEP-140 (PR #28), ios/doc/decisions/0084.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On an emulator set to German, month names, dates and amounts on the Transactions screen use German formats; screenshot in the notes
- [ ] #2 A per-app language chosen in Android settings changes the date and number formats too
- [ ] #3 The first weekday follows the device region wherever a calendar is shown, or the gap is recorded with its fix
- [ ] #4 Unit tests cover how the locale is derived, and iOS formatting is unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
