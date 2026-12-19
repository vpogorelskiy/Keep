---
id: KEEP-143
title: 'Android design pass in Penpot: Material look for the main screens'
status: To Do
assignee: []
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-01T12:28:00Z'
labels:
  - design
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-132
  - KEEP-113
references:
  - design/README.md
  - design/penpot-conventions.md
  - design/DESIGN_TOKENS.md
type: task
project: android
ordinal: 10000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. Design work in Penpot plus docs; no app code.

### Why
SkipUI renders SwiftUI as Jetpack Compose with Material 3, so the Android app is a Material app, not a copy of the iOS design (KEEP-113). Penpot is the source of truth, and every Android screen task's Definition of Done compares screenshots with Penpot, so Penpot needs Android boards first.

### Scope
1. Start from the KEEP-132 screenshots: what SkipUI gives by default and where it falls short.
2. Android boards in Penpot for: tab bar or navigation bar, Transactions list, Add Transaction, Home, Budgets, Overview, Settings root, the space open/create flow, the app lock overlay.
3. Decide the Android counterparts of iOS-only patterns: swipe actions (long-press menu or swipe-to-dismiss), multi-detent sheets (one detent or full screen), the glass toolbar, the tab bar's Add button (FAB?).
4. Map the tokens (colors, type scale, radii) to Material roles; record it in `design/DESIGN_TOKENS.md` or a new `design/android.md`.
5. `design/penpot-conventions.md`: how Android boards are named and organised.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Penpot has Android boards for the screens in scope, light and dark
- [ ] #2 The Android counterparts of swipe actions, multi-detent sheets, the glass toolbar and the Add tab are decided and drawn
- [ ] #3 The token-to-Material mapping and the Android board conventions are documented under design/
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
