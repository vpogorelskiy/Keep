---
id: KEEP-193
title: 'TipKit out of HelpApi: tips behind a SwiftUI anchor hook'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-22T20:43:00Z'
updated_date: '2026-12-23T16:42:00Z'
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

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Approved by the user on 2026-12-23, including the `KeepRootView` wiring.

### Design
- HelpApi/Presentation/Tips keeps only the hook, without TipKit:
  - `@MainActor public protocol FeatureTipAnchoring { func anchor(_ content: AnyView, tip: FeatureTipID, arrowEdge: Edge) -> AnyView }`
  - `EnvironmentValues.featureTipAnchoring: (any FeatureTipAnchoring)?`, default `nil`
  - `View.featureTip(_:arrowEdge:)`, same signature: delegates to the environment value, leaves the view as it is when `nil`
- Help/Tips gets the TipKit code: `HoldToSpeakTip`, `SplitReceiptTip`, `FeatureTipID.tip` (internal), `FeatureTipPreviews` + its Container key, `FeatureTipRuleEvents` (internal), and a new `TipKitFeatureTipAnchoring` with the old anchor modifier (previews observation, `.id(tip.id)`, iOS 17 / 26 popover workarounds unchanged). New Container key `featureTipAnchoring` in `Container+Help`.
- Wiring (differs from the description): Integration's `KeepRootView` sets `.environment(\.featureTipAnchoring, Container.shared.featureTipAnchoring())`, next to `platformPresenters` (ADR 0082, written after this task). Nothing goes into `AppUIDeps`; AppUI and the features don't change.
- Tip strings stay in HelpApi (`Strings.Help`): no TipKit in them, and an Android tip behind the same hook can use them.
- Packages: HelpApi drops FactoryKit; Help adds Assets (icons).

Rejected: the value through `AppUIDeps`, set by AppUI (the description): one more member of the shell's contract for something the shell never calls, and a second pattern next to `platformPresenters`.

### Phases
1. Before any change: `screen_screenshots screen:FeatureTips` as the baseline, with a new `test_splitReceiptPreview` (show the split tip, close it, Settings > Developer > Preview Tips, reopen Add Transaction, the preview shows).
2. Add the hook, move the TipKit code and its tests, wire `KeepRootView`, add TipKit to `APPLE_ONLY_MODULES`. Build, `test_package packages:Help,Integration`, lint, commit.
3. Docs: ADR 0062 (and its title in decisions/README), ADR 0081 (drop the known gap), ARCHITECTURE, UI_STRUCTURE, Integration README, stale comments.
4. Screenshots again, compare with the baseline; draft PR with `--base skip`. Validation is unit tests, lint and screenshots only: no `cloud_tests`, `affected_tests` or UI test suites (user, 2026-12-23).

### Failure paths
- Root doesn't set the hook: no tips, nothing else breaks. No log, because that is Android's normal state. Guarded by the FeatureTips screenshot tests, which fail without the popover.
- Environment not reaching the Add Transaction sheet: the split tip would be missing; the same screenshot tests cover it (the value is set above every sheet).
- TipKit configure/reset failures: `FeatureTipsController`, unchanged (logged, `trackError` on configure).
- No new I/O, decoding, permissions, network or cancellation.

### Tests per AC
- AC1: `git grep "import TipKit" ios/Packages` lists only Help; build.
- AC2: `fastlane lint`.
- AC3: `FeatureTipsScreenshotTests` (Hold to Speak, split tip in the sheet, Developer preview), light and dark, against the baseline; HelpTests (`FeatureTipID`, previews, controller); an Integration registration test that `featureTipAnchoring` resolves to `TipKitFeatureTipAnchoring`. The Hold to Speak preview uses the same previews observation as the split one and is covered by the controller tests, not by a screenshot.
- AC4: read through ADR 0062 and 0081.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
User, 2026-12-23: don't run cloud tests or UI tests to validate this task; unit tests and screenshots are fine.
<!-- SECTION:NOTES:END -->
