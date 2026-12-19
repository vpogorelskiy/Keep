---
id: KEEP-074
title: >-
  Quick-add from outside the app: Control Center, Lock Screen, Action Button and
  Home Screen quick actions
status: To Do
assignee: []
created_date: '2026-11-11T20:30:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - voice
  - tech
milestone: m-5
dependencies:
  - KEEP-028
references:
  - ios/ExpenseTracker/Siri/ExpenseTrackerAppShortcutsProvider.swift
priority: high
type: feature
project: ios
ordinal: 62000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Fast entry and automation are Keep's pitch, and voice- and Siri-first apps on the market market Action Button and one-tap logging. Keep has App Shortcuts (`ios/ExpenseTracker/Siri/ExpenseTrackerAppShortcutsProvider.swift`: voice expense, income, transfer, exchange) but no system controls and no Home Screen quick actions.

### Proposed behaviour

1. **Controls** (iOS 18+, `ControlWidgetButton`; the app's minimum is iOS 17, so they appear only on iOS 18+):
   - **Add Expense:** opens the app on the Add Transaction sheet.
   - **Voice Expense:** opens voice input.
   They can be placed in Control Center, on the Lock Screen (bottom controls) and on the Action Button.
2. **Action Button on iOS 17:** make sure the existing App Shortcuts are offered as Action Button shortcuts, with a clear name and SF Symbol.
3. **Home Screen quick actions** (the long-press menu on the app icon, `UIApplicationShortcutItem`; all supported iOS versions, no extension needed):
   - **Static:** Add Expense and Voice Expense (same behaviour as the controls).
   - **Dynamic:** up to 2 favorites (the first in the user's Favorites order), titled with the favorite's name and subtitled with its amount or "Any amount". Tapping one opens Add Transaction prefilled from that favorite, as tapping it in the Favorites tab does. The list is refreshed when favorites change and when the app goes to the background.
   - Handled both on cold launch and when the app is already running. If App lock (KEEP-073) is on, the app unlocks first, then performs the action.
4. **Marketing:** these entry points are what the Shortcuts recipes and App Store screenshots lead with; keep names short and localized.

### Notes

- The controls need a widget extension target (shared with KEEP-075 widgets) and an App Group only if a control needs data. These two buttons don't.
- Quick actions need no extension: dynamic items are set from the app (`UIApplication.shared.shortcutItems`), and favorites are local-only (decision 0015), so nothing synced is involved.
- Coordinate with KEEP-028 (Siri flow) so that opening voice input from a control, a quick action and Siri behave the same.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On iOS 18+, Add Expense and Voice Expense controls can be added to Control Center, the Lock Screen and the Action Button
- [ ] #2 Add Expense opens the Add Transaction sheet; Voice Expense opens voice input
- [ ] #3 On iOS 17, the App Shortcuts are available for the Action Button with a localized name and symbol
- [ ] #4 Control names and symbols are localized in every app language
- [ ] #5 ARCHITECTURE.md describes the widget extension target
- [ ] #6 Long-pressing the app icon shows Add Expense, Voice Expense and up to 2 favorites; the favorites list follows the user's Favorites order and updates after favorites change
- [ ] #7 Each quick action works from a cold launch and while the app is running, and waits for App lock to unlock first; a favorite opens Add Transaction prefilled
- [ ] #8 Quick action titles are localized; UI_STRUCTURE.md lists the quick actions and controls
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
