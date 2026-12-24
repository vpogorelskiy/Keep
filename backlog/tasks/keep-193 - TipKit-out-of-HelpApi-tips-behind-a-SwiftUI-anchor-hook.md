---
id: KEEP-193
title: 'TipKit out of HelpApi: tips behind a SwiftUI anchor hook'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-22T20:43:00Z'
updated_date: '2026-12-23T17:45:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-137
references:
  - https://github.com/vpogorelskiy/Keep/pull/22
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
- [x] #1 HelpApi imports no TipKit; the TipKit code lives in Help
- [x] #2 TipKit is in APPLE_ONLY_MODULES (check_module_graph.py) and fastlane lint passes
- [x] #3 Hold to Speak and Split Receipt tips and their Settings > Developer previews show as before, including the split tip inside the Add Transaction sheet
- [x] #4 ADR 0062 and ADR 0081 describe the new wiring
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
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
- AC3: `FeatureTipsScreenshotTests` (Hold to Speak, split tip in the sheet, Developer preview), light and dark, against the baseline; HelpTests (`FeatureTipID`, previews, controller); a registration test that `featureTipAnchoring` resolves to `TipKitFeatureTipAnchoring` (`HelpRegistrationsTests`, where the type lives) and an Integration registration test that the key resolves. The Hold to Speak preview uses the same previews observation as the split one and is covered by the controller tests, not by a screenshot.
- AC4: read through ADR 0062 and 0081.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
User, 2026-12-23: don't run cloud tests or UI tests to validate this task; unit tests and screenshots are fine.

Wiring: KeepRootView (Integration) sets the environment value, not AppUIDeps as the description suggests; approved by the user on 2026-12-23.
DoD 2: no visual change, so nothing to match in Penpot; the before and after screenshots are byte-identical. UI tests compile (built with the screenshot run) but, as the user asked, no UI test suite or cloud test ran.
AC 3: the Hold to Speak Developer preview is covered by unit tests only; the split one has a new screenshot test. The screenshots were taken before the last code commit, which only makes the modifier internal instead of private (Skip can't bridge private views); build and unit tests ran again after it.
HelpApi wasn't built for Android.

Review 2026-12-24 (full): 0 Critical, 7 Important (1 state, 1 concurrency, 1 silent-failure, 1 test-gap, 3 project-rule), 11 Advisory; added: none (needs judgment).
Fixed: the environment value is not optional any more, so the modifier has one branch and the anchored view keeps its identity (state); the stand-in draws no tip and logs on Apple only, where a missing hook is a regression, and stays silent on Android, its normal state (silent-failure); `HelpApi` has a test target now and `FeatureTipModifier` is covered (test-gap); the ADR says `HelpApi` must build for Android, instead of claiming it does (project-rule); the Preview Tips row has an accessibility identifier, so `revealElement` finds it (project-rule); the new singleton has an identity test, and `FeatureTipAnchoring` is class-bound for it (project-rule).
Advisories fixed: `--ui-show-tips none` is a named value now, instead of an empty string that meant `.show([])` by accident; the negative assertion says why the fixture can't donate the event; AC 3 says where the type assertion lives.
Left as they are (advisory): the internal-not-private modifier and its reason, the Android seam of `FeatureTipID.tip`, and the comment and doc style.
Rule gaps: the `if`/`else` that resets a view, the missing-seam silence and the new test target are all `swift-correctness.md`/`unit-tests.md` rules that need judgment, so no lint or rule line was added.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
TipKit is out of HelpApi. HelpApi keeps .featureTip(_:arrowEdge:) and hands the view to the FeatureTipAnchoring in the SwiftUI environment; without one, a stand-in draws no tip, so no tip shows (Android, previews). The TipKit code (tip types, previews, rule events, popover workarounds) moved to Help behind TipKitFeatureTipAnchoring, and Integration's KeepRootView sets it, next to platformPresenters. TipKit is in APPLE_ONLY_MODULES, so lint keeps it out of shared code. ADR 0062, ADR 0081, UI_STRUCTURE and the Integration README describe the new wiring.

After the review (2026-12-24): the environment value is not optional, so the modifier has one branch and the anchored view keeps its identity; the stand-in logs on Apple, where a missing hook is a regression, and stays silent on Android; HelpApi has a test target and FeatureTipModifier is covered; the Preview Tips row has an accessibility identifier for the screenshot test.

Verified: build, lint, 31 module-graph tests, Help and Integration unit tests (118 passed, 0 failed, 1 skipped), and six before/after screenshots that are byte-identical. No cloud or UI test suites, as the user asked.
<!-- SECTION:FINAL_SUMMARY:END -->
