---
id: KEEP-138
title: Replace the UIKit representables with SwiftUI or platform seams
status: To Do
assignee: []
created_date: '2026-12-01T12:27:00Z'
updated_date: '2026-12-22T21:36:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-113
  - KEEP-118
references:
  - backlog/tasks/keep-118 - Reorder-categories.md
type: chore
project: ios
ordinal: 16000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2. **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Why
The 7 `UIViewRepresentable`/`UIViewControllerRepresentable` wrappers don't exist on Android: the share sheets, the document picker and browser, the UIKit drag in `CategoriesListView`, and `WindowSceneReader`. Each needs a SwiftUI version that SkipUI supports, or a protocol with a per-platform implementation.

### Scope (decide per wrapper in the plan)
- **Document picker and browser** → `.fileImporter` / `.fileExporter` where the iOS flow allows it. If iCloud flows need UIKit, a `DocumentPicking` seam whose Android side uses the Storage Access Framework (KEEP-142).
- **Share sheet** → `ShareLink` with `Transferable` on iOS. SkipUI's `ShareLink` shares only text and URLs, so sharing a `.wg` or CSV file goes through a `FileSharing` seam (Android: an `ACTION_SEND` intent with a FileProvider URI).
- **Categories drag reorder** → SwiftUI `onMove`/`draggable`. Coordinate with **KEEP-118** (Reorder categories), which changes the same view; do this after it or fold it in.
- **WindowSceneReader** → remove it, or keep it as iOS-only code used only from Integration or the app target.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 No UIViewRepresentable or UIViewControllerRepresentable remains in feature packages or CoreUI, except iOS implementations behind a protocol registered from Integration
- [ ] #2 File sharing, document picking and category reordering work as before on iOS; the UI suites that cover them pass
- [ ] #3 Light/dark screenshots of the touched screens are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
