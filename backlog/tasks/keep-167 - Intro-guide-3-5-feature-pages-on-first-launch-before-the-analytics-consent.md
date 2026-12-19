---
id: KEEP-167
title: 'Intro guide: 3-5 feature pages on first launch, before the analytics consent'
status: To Do
assignee: []
created_date: '2026-12-08T19:48:00Z'
updated_date: '2026-12-16T12:49:00Z'
labels:
  - design
milestone: m-4
dependencies: []
references:
  - KEEP-084
  - KEEP-166
  - KEEP-114
  - ios/doc/decisions/0050-opt-in-analytics-consent-no-att.md
priority: high
type: feature
project: ios
ordinal: 112000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Stage 2 of 3 of the in-app guidance** (decided with the user 2026-12-08):
1. KEEP-084: TipKit tips at the entry points of the least obvious features (voice input, split transactions).
2. **This task:** a few short intro screens on first launch.
3. KEEP-166: Help in Settings with a full guide per feature.

This reverses the 2026-11-12 decision "no first-launch slide deck" (user, 2026-12-08): a short intro, kept to 3–5 pages with little text, and never a guided tour that moves through the real screens.

### What
- 3–5 pages shown on first launch, **just before the usage statistics question** (`AnalyticsConsentScreen`, KEEP-114, ADR 0050). Each page: a short title, one or two sentences, and an image showing a piece of the real UI.
- Lives in the `IntroGuide` package: new `IntroGuideStep`s before `.analyticsConsent`, inside the existing full-screen overlay in `AppRootView` (the recovery screen still comes first). A step is answered once the user has gone past it; the answer is stored on the device and the pages never show again.
- Images: Penpot boards built from the real components and design tokens, **text-free** (neutral bars instead of text, numbers and icons stay), so one image works in every language. Exported as SVG into an asset catalog with Any/Dark appearances and Preserve Vector Data. This is the first task with such images, so it runs the **SVG check**: export one board, check it on the simulator and on a device (the user runs the device check) in both themes, record what renders (text, blur, glass and some filters may not), then draw the rest. KEEP-166 reuses the findings and the board style.
- Illustrations are decorative (`accessibilityHidden`); the text carries the meaning.

### Open questions (answer before planning)
- Which pages. A starting proposal: what Keep is and where the data lives (privacy, no account); fast entry and hold + to speak; split a receipt; share with family; Siri and Shortcuts.
- Skip on every page, or only Continue?
- Paging style: swipeable pages with dots, or a Continue button only.
- Do the KEEP-084 tips for voice and split still show after the intro covered them? (Likely yes: the tip appears later, at the real control.)
- Testers who already answered the consent question: show them the new pages once, or not? (The app isn't on the App Store yet, so this only affects TestFlight.)
- Can the intro be replayed, e.g. from Help (KEEP-166)?
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On first launch, the intro shows its 3-5 pages before the usage statistics question; each page has a short localized text and an illustration, and the last page leads to the consent question
- [ ] #2 Once the user has gone past the pages they never show again; the answer is stored on the device and the recovery screen still comes first when it's needed
- [ ] #3 One SVG exported from Penpot was checked on a device in light and dark before the rest; the findings are recorded in the notes
- [ ] #4 Penpot has text-free Light and Dark boards for every page; the exported SVGs are in an asset catalog with Any/Dark appearances and vector data preserved
- [ ] #5 UI tests skip the pages by default through a launch argument (like the consent answer in BaseUITest), and one UI test walks through them; light/dark screenshots match Penpot
- [ ] #6 All new strings are localized in every app language; UI_STRUCTURE.md documents the pages
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
