---
id: DRAFT-031
title: 'Android: format dates and numbers in the device language'
status: Draft
assignee: []
created_date: '2026-12-28T17:27:00Z'
labels:
  - android
  - skip
  - skip-branch
dependencies: []
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: month names, dates and amounts follow the device (or per-app) language and region on Android.

Why: found in KEEP-140. Swift's Locale.current is en_001 on Android whatever the device language is, so translated screens show English month names and number formats. KEEP-140 fixed only the default currency, by reading the Java system locale (android/Sources/Keep/Startup/DeviceLocale.swift).

Also check: Calendar in the environment (\.calendar) is unavailable on Android, so first weekday and calendar may need the same treatment.

Related: KEEP-140 (PR #28), ios/doc/decisions/0084.
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
