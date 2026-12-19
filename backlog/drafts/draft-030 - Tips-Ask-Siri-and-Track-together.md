---
id: DRAFT-030
title: 'Tips: Ask Siri and Track together'
status: Draft
assignee: []
created_date: '2026-12-08T19:48:00Z'
updated_date: '2026-12-11T01:08:00Z'
labels: []
dependencies: []
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Taken out of KEEP-166 on 2026-12-08: when the guidance was split into three stages (KEEP-084 tips, KEEP-167 intro, KEEP-166 Help), these two tips fitted none of them. They use the TipKit setup from KEEP-084 (types and events in HelpApi, ADR 0062).

| Tip | Anchor | Shown when | Invalidated when |
|---|---|---|---|
| **Ask Siri** | Inline `SiriTipView` with the real phrase ("Add expense in Keep"), **top of the Transactions tab** (decided 2026-12-08) | After the first voice entry | Dismissed, or a Siri intent ran |
| **Track together** | Settings › Shared access row | About a week after first launch | Shared access opened |

- The Siri intents live in the app target (`Keep/Siri/`): `SiriTipView` gets its intent from the app target through Deps.
- No paywall: the app is free (ADR 0045).
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
