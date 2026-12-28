---
id: DRAFT-033
title: 'Android CI: build the APK on a macOS runner with Xcode'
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
Goal: a PR into skip fails when the Android app no longer builds.

Why: CI only builds the shared packages and runs their tests. KEEP-140 tried an APK job on the Linux runner, but Gradle's skip plugin --prebuild needs xcrun, so it needs a macOS runner with Xcode 27.2. Weigh runner availability and cost. KEEP-152 (Android release pipeline) may need the same runner.

Related: KEEP-140 (PR #28), ios/doc/decisions/0083, ios/doc/decisions/0084.
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
