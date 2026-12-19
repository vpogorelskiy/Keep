---
id: KEEP-079
title: 'Apple Watch app: quick entry from favorites and voice'
status: To Do
assignee: []
created_date: '2026-11-11T20:31:00Z'
updated_date: '2026-12-16T20:34:00Z'
labels:
  - voice
  - tech
  - design
milestone: m-4
dependencies: []
priority: low
type: feature
project: ios
ordinal: 67000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Other apps on the market offer Watch entry, and "log it from the wrist right after paying" fits Keep's fast-entry and voice pitch.

### Proposed behaviour (first version)

1. A watchOS app with **Favorites** (tap → amount entry if the favorite has no fixed amount → save) and **Voice** (dictation → the same voice parser as the phone → a draft).
2. A **complication / Smart Stack widget** that opens quick entry.
3. Saved entries go to the phone, which writes them to the document. The Watch doesn't open the Automerge file.

### Architecture (needs an ADR)

- Transport: WatchConnectivity (`transferUserInfo`, queued, delivered when the phone is reachable) vs App Intents running on the phone. Entries must survive the phone being away (queue on the Watch).
- The voice parser must be shareable with watchOS (a package without UIKit dependencies), or the raw text is sent and parsed on the phone.

### Open questions

- Does it need the favorites list synced to the Watch (local-only favorites, decision 0015)? Yes, through the same channel.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A watchOS app lists favorites and saves a transaction from one, asking for the amount when the favorite has none
- [ ] #2 Voice entry on the Watch creates a draft parsed like phone voice input
- [ ] #3 Entries made while the phone is unreachable are queued and arrive later without duplicates
- [ ] #4 A complication or Smart Stack widget opens quick entry
- [ ] #5 An ADR records the Watch-to-phone transport and where parsing runs
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
