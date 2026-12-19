---
id: KEEP-166
title: 'Help in Settings: a full guide to each feature (native or web)'
status: To Do
assignee: []
created_date: '2026-12-08T19:40:00Z'
updated_date: '2026-12-11T15:04:00Z'
labels:
  - design
  - voice
milestone: m-4
dependencies:
  - KEEP-084
  - KEEP-167
references:
  - KEEP-084
  - KEEP-167
  - KEEP-164
priority: high
type: feature
project: ios
ordinal: 111000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Stage 3 of 3 of the in-app guidance** (decided with the user 2026-12-08):
1. KEEP-084: TipKit tips at the entry points of the least obvious features (voice input, split transactions).
2. KEEP-167: a few short intro screens on first launch, before the analytics consent.
3. **This task:** Help in Settings, a full guide to each feature, plus answers to the questions that would otherwise become support emails.

The Ask Siri and Track together tips that were here moved to a draft ("Tips: Ask Siri and Track together").

### First: native screens or a web page? (decide with the user, record in an ADR)
| | Native screens | Web pages next to the landing page (KEEP-164) |
|---|---|---|
| Offline | Works offline, like the rest of the app | Needs a connection |
| Try it, Siri | **Try it** buttons that open the real feature; `SiriTipView` and `ShortcutsLink` | No Try it; links only |
| Languages | The existing xcstrings pipeline, 21 languages | New work: KEEP-164 leaves landing-page localization out of scope |
| Updates | Only with an app release | Any time, without a release |
| Reach | Only inside the iOS app | One copy for iOS, the planned Android app and the landing page; found by search engines |
| Privacy | Nothing leaves the device | Static pages, no tracking (KEEP-164 rules), but opening one is a network request |

A hybrid is possible: short native topics with Try it, plus "Read the full guide" linking to the web page.

### Content (either way)
- **Entry point:** a **Help** row in Settings' About card, above Support Keep.
- **Topic:** title, illustration, 2–4 short paragraphs; natively also a **Try it** button that opens the feature (hidden when it isn't available).
- **How-to topics:** Add by voice (Try it: the voice sheet); Split a receipt (Try it: Add Transaction in split mode, which needs a new start option, since `editGroup` only edits); Siri and Shortcuts (`SiriTipView`, `ShortcutsLink`); Favorites; Drafts; Several currencies; Export and import. No Apple Pay, Recurring or Budget topics for now (decided 2026-12-08).
- **Questions (three, decided 2026-12-08):** Where is my data stored? (on the device and in the user's own iCloud file, no Keep servers) · How does sharing with my family work, and does my partner need anything? · What happens if I delete the app or change phones?
- **Show tips again:** a native row in Help that resets the TipKit tips (KEEP-084). `Tips.resetDatastore()` is documented as "call before `Tips.configure`"; if a runtime reset doesn't work, set a flag and reset on the next launch, with a one-line confirmation (ask for the text).
- **Automation recipes** (Action Button, Back Tap, NFC, Apple Pay): in the Siri and Shortcuts topic, or as web pages if the guide goes on the web.

### Illustrations
Penpot page "Guide", one text-free board per topic, `Guide / <Topic> / {Light|Dark}`, in the board style and with the SVG findings from KEEP-167. Native: SVG in an asset catalog (Any/Dark, Preserve Vector Data). Web: the same boards exported for the page. Decorative (`accessibilityHidden` / empty `alt`); the text carries the meaning.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Native screens, web pages or a hybrid: decided with the user and recorded in an ADR with the rejected alternatives, before any implementation
- [ ] #2 Settings has a Help row in the About card that opens the guide: Add by voice, Siri and Shortcuts, Split a receipt, Favorites, Drafts, Several currencies, Export and import, plus the three questions
- [ ] #3 Each topic has an illustration and its text; native topics have a Try it button where the feature exists, and the Siri topic uses SiriTipView and ShortcutsLink; web topics are also linked from the landing page
- [ ] #4 Help has a Show tips again row that resets the tips
- [ ] #5 Penpot has a Guide page with text-free Light and Dark boards for every topic, built with the KEEP-167 SVG findings
- [ ] #6 All new text is localized in every app language (the web's languages are part of the decision); UI tests cover opening Help and a topic; UI_STRUCTURE.md documents Help
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
