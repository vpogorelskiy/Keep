---
id: KEEP-125
title: Package manifests on swift-tools-version 6.0 and Factory 3.x
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T10:55:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies: []
references:
  - https://github.com/hmlongco/Factory
  - https://swiftpackageindex.com/hmlongco/Factory
  - .claude/skills/ios-add-feature-module/SKILL.md
type: chore
project: ios
ordinal: 2000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 0 (KEEP-113). **Base branch:** `main`. Framework-neutral and small.

### Why
- Skip Fuse builds with the Swift 6 toolchain and the Swift SDK for Android. All package manifests are on `swift-tools-version: 5.9`.
- Swift Package Index shows Factory building for Android only from 3.x. The app is on 2.x (`from: "2.3.0"` in AppUI, resolved 2.5.x).

### Scope
1. Every `ios/Packages/**/Package.swift` → `swift-tools-version: 6.0` with `swiftLanguageModes: [.v5]`. Strict concurrency stays as it is: Swift 6 language mode is a separate decision.
2. Factory → 3.x in every manifest. Fix the call sites the 3.x API changes (check the scope and `@Injected` API changes in the release notes).
3. Update the package template in the `ios-add-feature-module` skill and any version mentioned in `ios/AGENTS.md`.

### Coordination
KEEP-120 and KEEP-119 rewrite many manifests. Land this between them, or right after them, to avoid conflicts.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Every Package.swift under ios/Packages uses swift-tools-version 6.0 and Swift 5 language mode
- [ ] #2 Factory resolves to 3.x in Package.resolved and every package that uses it
- [ ] #3 fastlane build, test_all and lint are green
- [ ] #4 The ios-add-feature-module skill's manifest template matches the new header and Factory version
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
