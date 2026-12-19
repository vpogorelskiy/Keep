---
id: KEEP-107
title: >-
  Apple Pay automation: does a shortcut from an iCloud link run without a manual
  first run? (other-app shortcut check)
status: To Do
assignee: []
created_date: '2026-11-29T16:14:00Z'
updated_date: '2026-12-16T20:29:00Z'
labels:
  - apple-pay
milestone: m-4
dependencies: []
references:
  - KEEP-103
  - KEEP-027
priority: low
type: spike
project: ios
ordinal: 90000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
KEEP-103's Apple Pay setup has a "Test the shortcut" step because KEEP-027 found (iPhone, iOS 27, 2026-11-27) that Shortcuts asks "Allow … to run actions from Keep?" only when the shortcut is run by hand: with the Keep shortcut freshly installed from its link and the automation on, a payment before any manual run did nothing (no prompt, no run, payment lost). After one manual run, payments ran with no prompt (5 of 5).

The user's impression is that another expense tracker's shortcut (iCloud link from its settings, "Add again") works without such a step. That was never tested from a clean install: during KEEP-027, that app's shortcut had been run by hand at least once (it answered "Connected").

Goal: find out whether a shortcut installed from an iCloud link can run from its Wallet automation without a manual first run, and if the other app's can, why ours can't. If the step turns out unnecessary, KEEP-103's checklist can drop or merge "Test the shortcut" (raised by the user 2026-11-29 during KEEP-103).

Device check (user, iPhone with iOS 27):
1. Delete the other app's shortcut and automation; re-add from its link; turn the automation on; pay with Apple Pay in a store without running the shortcut by hand. Does it log the payment? Any prompt?
2. Same for the Keep shortcut (current link), to confirm KEEP-027's result on the current build.
3. If the other app works and Keep doesn't: compare the two links' unsigned plists (`shortcuts sign` input / iCloud record) for flags that differ (e.g. run without asking / permission entries).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The other app's shortcut, freshly installed with its automation on, was tested with a payment and no manual run; the result (logged or not, any prompt) is in the notes
- [ ] #2 The same test was repeated with Keep's current shortcut link
- [ ] #3 If the results differ, the plist differences are listed and a recommendation for KEEP-103's "Test the shortcut" step is written in the notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
