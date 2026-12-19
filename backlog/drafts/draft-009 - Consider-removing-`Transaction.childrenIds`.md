---
id: DRAFT-009
title: Consider removing `Transaction.childrenIds`
status: Draft
assignee: []
created_date: '2026-11-06T14:12:00Z'
labels:
  - idea
  - data
dependencies: []
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Children are also found by their `parentId`, and keeping both needs repair and fallback logic (hydration repair, the split loader's `parentId` fallback).

From the former `ios/doc/Release todos.md`, "Ideas" (not scheduled).
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
