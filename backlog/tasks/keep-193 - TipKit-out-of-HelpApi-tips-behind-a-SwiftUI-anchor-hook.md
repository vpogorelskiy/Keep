---
id: KEEP-193
title: 'TipKit out of HelpApi: tips behind a SwiftUI anchor hook'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-22T20:43:00Z'
updated_date: '2026-12-23T16:34:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-137
priority: medium
type: chore
project: ios
ordinal: 137000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

HelpApi (shared, builds for Android under Skip) imports TipKit in Presentation/Tips: the two tip types, the featureTip(_:arrowEdge:) modifier with its iOS 17 / iOS 26 popover workarounds, FeatureTipPreviews and FeatureTipRuleEvents. TipKit is Apple-only, so HelpApi can't compile for Android, and TipKit is the one framework ADR 0081 leaves out of APPLE_ONLY_MODULES (Known gaps).

Suggested fix (from the KEEP-137 discussion): HelpApi keeps .featureTip(id, arrowEdge:) but without TipKit: it reads a FeatureTipAnchoring value from the SwiftUI environment and delegates to it; the default anchors nothing. The TipKit code moves to Help (tip types, popover workarounds unchanged, previews, rule events) with a TipKitFeatureTipAnchoring. Integration hands it to AppUI through AppUIDeps, and AppUI sets the environment value once at the root. Android shows no tips by default, or later a Compose version behind the same hook. Update ADR 0062 (features anchor tips through HelpApi) and ADR 0081 (drop the known gap).

Risk: the split tip sits in the Add Transaction sheet, so the environment value must reach into sheets; check with screenshots or the affected UI tests.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 HelpApi imports no TipKit; the TipKit code lives in Help
- [ ] #2 TipKit is in APPLE_ONLY_MODULES (check_module_graph.py) and fastlane lint passes
- [ ] #3 Hold to Speak and Split Receipt tips and their Settings > Developer previews show as before, including the split tip inside the Add Transaction sheet
- [ ] #4 ADR 0062 and ADR 0081 describe the new wiring
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
