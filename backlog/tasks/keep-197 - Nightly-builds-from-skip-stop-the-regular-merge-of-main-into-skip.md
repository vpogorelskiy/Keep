---
id: KEEP-197
title: Nightly builds from skip; stop the regular merge of main into skip
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-23T10:32:00Z'
updated_date: '2026-12-23T10:52:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-195
priority: high
type: chore
project: shared
ordinal: 141000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Base branch:** `skip` (label `skip-branch`).

### Why
User's decisions, 2026-12-23: until KEEP-141 the nightly TestFlight build comes from `skip`, and `main` is no longer merged into `skip` regularly. Tasks of milestone m-8 branch off `skip` and merge into it; all other tasks branch off `main` and merge into it.

**Known consequence:** work merged into `main` isn't in the nightly build until someone merges `main` into `skip`.

### Scope
1. Remove the rule to sync weekly or before a task, with its build: root AGENTS.md, the backlog-task skill, the docstring of `scripts/sync_skip.py`, ADR 0075. Keep the script for a sync on request and for KEEP-141.
2. `ios/scripts/nightly/`: `nightly_beta.sh` and `install_nightly.sh` use `origin/skip`.
3. A failed nightly: the fix task (still committed to `main`'s backlog) gets the `skip-branch` label and milestone m-8, and its workspace starts from `origin/skip`. Update `nightly_fix_task.rb`, its tests, `ios/doc/NIGHTLY_BETA.md` and ADR 0055/0063.
4. Reinstall the nightly job (ask first). Its worktree `~/Developer/keep-nightly` is missing, so the job has failed with exit 127 since the last upload (build 16, 2026-12-21).

KEEP-141 has to point the nightly back at `main`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 No document or skill asks for a regular merge of main into skip
- [ ] #2 A nightly dry run from the installed job builds its notes from origin/skip
- [ ] #3 A nightly test failure creates a task labelled skip-branch whose workspace starts from origin/skip (covered by the lane tests)
- [ ] #4 The nightly job is installed and its worktree exists
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
