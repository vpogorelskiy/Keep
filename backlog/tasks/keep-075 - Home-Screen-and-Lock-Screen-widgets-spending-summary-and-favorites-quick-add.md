---
id: KEEP-075
title: 'Home Screen and Lock Screen widgets: spending summary and favorites quick-add'
status: To Do
assignee: []
created_date: '2026-11-11T20:30:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - design
  - tech
  - data
milestone: m-5
dependencies:
  - KEEP-074
references:
  - KEEP-073
priority: medium
type: feature
project: ios
ordinal: 63000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Widgets are common among other budgeting apps on the market and support Keep's fast-entry pitch and App Store screenshots. KEEP-074 adds the widget extension and the action controls; this task adds widgets that show data.

### Proposed widgets

| Widget | Sizes | Content | Tap |
|---|---|---|---|
| **This month** | Small, Lock Screen rectangular | Expenses this month in the default currency, and today's total | Opens Overview |
| **Favorites** | Medium, Large | 4 / 8 favorites as interactive buttons (iOS 17 `Button(intent:)`) | Opens Add Transaction prefilled from the favorite |
| **Add** | Lock Screen circular | + icon | Opens Add Transaction |

### Data and architecture (needs an ADR)

- The widget extension must not open the Automerge document or SwiftData store. The app writes a small **widget snapshot** (month total, today total, default currency, favorites list) to the App Group container whenever data changes, then calls `WidgetCenter.reloadAllTimelines()`.
- Favorites are local-only (decision 0015), which fits a local snapshot.
- **Privacy:** while App lock (KEEP-073) is on, widgets show no amounts unless the user turns on "Show amounts in widgets". Lock Screen widgets use `privacySensitive()`.

### Open questions

- Mockups: widget boards in Penpot.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 This month (small, Lock Screen rectangular), Favorites (medium, large) and Add (Lock Screen circular) widgets are available in the widget gallery
- [ ] #2 Widget data comes from an App Group snapshot written by the app; the extension never opens the Automerge document or the SwiftData store; an ADR records this
- [ ] #3 Widgets refresh after a transaction or favorite changes, including changes synced from another device
- [ ] #4 Favorite buttons open Add Transaction prefilled from that favorite
- [ ] #5 With App lock on, amounts are hidden unless Show amounts in widgets is on; Lock Screen widgets are privacy-sensitive
- [ ] #6 Widget strings localized; screenshots in light and dark checked against Penpot
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
