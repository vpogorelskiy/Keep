---
id: DRAFT-032
title: 'Android: stop TalkBack reading icon asset names'
status: Draft
assignee: []
created_date: '2026-12-28T17:27:00Z'
labels:
  - android
  - skip
  - skip-branch
dependencies: []
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: TalkBack reads a meaningful label or nothing for icons, never the asset name.

Why: found in KEEP-140. SkipUI gives symbol images their asset name as the accessibility text, so TalkBack says names such as glyph.gear.bold. The tab items are already named (TabBarAccessibility); other icons are not.

Decide: a fix in our icon helper, or upstream in SkipUI.

Related: KEEP-140 (PR #28).
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
