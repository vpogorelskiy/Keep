---
id: KEEP-128
title: >-
  Pilot: one repository stream on AsyncSequence and one view model on
  @Observable
status: To Do
assignee: []
created_date: '2026-12-01T12:25:00Z'
labels:
  - tech
  - android
  - skip
milestone: m-8
dependencies:
  - KEEP-120
references:
  - ios/AGENTS.md
  - ios/doc/decisions/0039-local-store-sqlite-grdb.md
  - >-
    backlog/tasks/keep-119 -
    Integration-module-as-the-composition-root-AppUI-and-features-see-only-Api-packages-storage-wiring-out-of-features.md
  - https://skip.dev/docs/modules/skip-model/
type: spike
project: ios
ordinal: 5000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 1 (replaces KEEP-113's AC #3). **Base branch:** `main`: it is ordinary iOS code, and it's safe on iOS 17.

### Why
Skip Fuse has no Combine. The app has about 155 `AnyPublisher`, 58 `.sink` and 48 `ObservableObject` view models with 266 `@Published`. This pilot sets the pattern and measures the cost before the go/no-go decision.

### Scope
1. Pick one small feature in the plan (e.g. Tags or Currencies).
2. **Stream:** its repository observation goes from `AnyPublisher` to an `AsyncSequence` (GRDB `ValueObservation.values(in:)` or `AsyncStream`), cancelled with the consumer's task. Other callers keep a Combine bridge until the full migration task.
3. **View model:** `@MainActor @Observable final class`, dependencies through `init(deps:)` instead of `@Injected` (KEEP-119 leaves that change to the @Observable migration), subscriptions started in `.task`, no `import Combine`.
4. **Tests:** adapt the view-model tests (no more waiting on `$published`); test cancellation.
5. **Rules:** change "No `@Observable` yet" in `ios/AGENTS.md` (line 69) and the matching rule in `.claude/rules/ios/`. Add an ADR with the rejected alternatives: OpenCombine, and SkipModel's `ObservableObject` (publishers limited to `Failure == Never`).
6. **Estimate:** in the notes, count streams, sinks and view models per package, with an effort estimate for the rest.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 One repository observation is exposed as an AsyncSequence, and a test shows it stops when the consumer's task is cancelled
- [ ] #2 One view model is @Observable, gets its dependencies through init(deps:) and does not import Combine; its tests pass
- [ ] #3 ios/AGENTS.md and the relevant rule describe the new view-model and stream pattern; an ADR records it with the rejected alternatives
- [ ] #4 The notes estimate the remaining migration per package (streams, sinks, view models)
- [ ] #5 fastlane build, test_all and lint are green
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
