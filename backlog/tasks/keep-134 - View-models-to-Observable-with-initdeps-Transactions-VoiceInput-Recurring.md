---
id: KEEP-134
title: >-
  View models to @Observable with init(deps:): Transactions, VoiceInput,
  Recurring
status: To Do
assignee: []
created_date: '2026-12-01T12:26:00Z'
updated_date: '2026-12-22T21:37:00Z'
labels:
  - tech
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-133
  - KEEP-119
references:
  - ios/Packages/Features/Transactions/
  - ios/Packages/Features/VoiceInput/
  - ios/Packages/Features/Recurring/
type: chore
project: ios
ordinal: 12000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 2 (batch 1 of 3). **Base branch:** `skip` (label `skip-branch`, since KEEP-194). Wait for KEEP-195, which brings KEEP-133 and KEEP-137 into `skip`.

### Goal
The view models in Transactions, VoiceInput and Recurring follow the KEEP-128 pattern: `@MainActor @Observable`, dependencies through `init(deps:)` instead of `@Injected`, storage streams consumed with `for await` in `.task`, and no `import Combine`.

### Notes
- Transactions holds the most Combine (15 files) and 29 of the 57 `@Injected` sites KEEP-119 counted. Split the PR by screen if it gets large: list, Add Transaction form, split, drafts.
- The Deps adapters live in the Integration module (KEEP-119).
- Remove any temporary publisher bridges KEEP-133 left in these packages.
- View tests (`waitUntil` on published state) move to observing `@Observable` state. Keep the existing behavior tests rather than rewriting them.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Transactions, TransactionsApi, VoiceInput and Recurring contain no ObservableObject, @Published, @Injected in view models, or import Combine
- [ ] #2 Their unit tests pass, and the Transactions, Add Transaction, voice and recurring UI suites pass
- [ ] #3 Light/dark screenshots of the touched screens are unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-22 (KEEP-113 go, ADR 0080): Sizes from KEEP-128: Transactions XL (9 streams, 6 VMs, 17 test files), Recurring L, VoiceInput S. Decide swift-async-algorithms vs several .task for combined streams before starting.
<!-- SECTION:NOTES:END -->
