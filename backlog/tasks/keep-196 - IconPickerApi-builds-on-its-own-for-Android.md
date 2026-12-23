---
id: KEEP-196
title: IconPickerApi builds on its own for Android
status: To Do
assignee: []
created_date: '2026-12-23T09:53:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-195
references:
  - https://github.com/vpogorelskiy/Keep/pull/18
  - ios/doc/decisions/0076
priority: low
type: bug
project: android
ordinal: 140000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Problem
`skip android build` of `ios/Packages/Features/IconPickerApi` fails every time:
`Core/Icons/Sources/Icons/Presentation/CatalogOrSystemIcon.swift:2:8: error: no such module 'SwiftUI'`.
The failure is older than KEEP-195 (origin/skip at 8f09aa17 fails the same way). Icons builds on its own, and the shell's assembleDebug compiles both packages, so the app isn't affected.

### What is known
- Skip builds a package through a generated mirror (`.build/swiftui-imports-package/<Package>/Package.swift`). It maps `import SwiftUI` to `SkipCompatibilitySwiftUI` (module alias on the SkipFuseUI product) only for that package's own targets. Icons is a dependency there. This is the likely cause, not proven.
- Tried in KEEP-195 without success: declaring the same moduleAliases on SkipFuseUI in Icons' Package.swift.
- CategoriesApi also depends on Icons, through IconPickerApi. It and RecurringApi failed at first and passed on a retry, so build order may matter; compare their graphs with IconPickerApi's.

### How to reproduce
From bash: `source android/scripts/env.sh`, then in `ios/Packages`: `skip android build --plain --package-path Features/IconPickerApi`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 skip android build of Features/IconPickerApi passes from a clean checkout and on a repeated build
- [ ] #2 The cause is written down in the notes; if it's a Skip bug, it's reported upstream or worked around with a comment that says why
- [ ] #3 The other shared packages and the shell's assembleDebug still build; fastlane build passes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
