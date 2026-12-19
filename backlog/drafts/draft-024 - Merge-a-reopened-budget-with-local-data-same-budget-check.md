---
id: DRAFT-024
title: Merge a reopened budget with local data (same-budget check)
status: Draft
assignee: []
created_date: '2026-11-09T14:22:00Z'
labels:
  - sync
  - data
milestone: m-4
dependencies: []
type: feature
project: ios
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Split out of KEEP-016 on 2026-11-09. For the first release, opening any budget file prompts to overwrite local data, and merging is out. This keeps the idea for later.

### Idea

Someone who stopped sharing or let Premium lapse, and later reopens the same family file, keeps the entries made in between instead of overwriting them.

### Approach (from KEEP-016)

- **Same-budget check:** two documents are the same budget when their Automerge histories share a change (`getHistory()` overlap). This adds nothing to the file: no format change and no migration. It relies on `makeEmptyDocument` starting each budget from a random actor, and on sharing, leaving and Premium lapse all keeping the history. A budget created by erasing data counts as a new budget.
- **Merge path:** same-budget cases merge with Automerge instead of replacing, before `switch(to:injecting:)`; `DocumentConflictResolver` already merges. Documents that aren't the same budget are never merged, because their root maps would conflict and one side's data would be hidden.
- **UI it would bring back:** Resume / Rejoin ("Rejoin Without My Changes"), "Update from This Copy", and the free user's one-way "Update from Family budget".

### Caveats

- Documents rebuilt from SwiftData (recovery screen) start a new history, so they never count as the same budget.
- Unlike replaying journaled edits, this merge only combines documents with shared history, so deletes and field-level merges keep working.
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
