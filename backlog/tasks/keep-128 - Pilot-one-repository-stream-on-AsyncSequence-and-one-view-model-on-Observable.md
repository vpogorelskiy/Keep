---
id: KEEP-128
title: >-
  Pilot: one repository stream on AsyncSequence and one view model on
  @Observable
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-01T12:25:00Z'
updated_date: '2026-12-20T10:59:00Z'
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

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Pilot feature: **Tags** (one repository observation, two small view models, deps already through init(deps:)). Rejected: Currencies (two stores with three publishers and larger view models; more work for the same pattern).

### Phase 1: stream
- `TagRepository.tagUsagePublisher` -> `func tagUsageUpdates() -> AsyncStream<[TagUsage]>`; `ObserveTagsUseCase.execute()` returns the same type. Each call makes a new stream: current value first, then changes, `.bufferingNewest(1)`.
- `ObservedQuery` gets `updates()`, fed by its existing subject and released in `onTermination`. This keeps "reload() returns after the value is published". The Combine inside SQLiteStore stays until KEEP-133.
  - Rejected: GRDB `ValueObservation.values(in:)` (loses that reload guarantee, changes what the repository observes); `subject.values` (still a Combine type at the API, and drops values without demand).
- Settings' tag count is the only other caller: Integration bridges the stream to `AnyPublisher` with a small internal helper (task cancelled with the subscription), removed by KEEP-133.

### Phase 2: view models
- `TagsListViewModel` and `TagsPickerViewModel`: `@MainActor @Observable final class`, no `import Combine`. `start()` + `AnyCancellable` becomes `func observeTags() async` (a `for await` loop), run from `.task`; a reappearing view subscribes again and gets the current value.
- Views: `@StateObject` -> `@State`. Measured with Xcode 27.2 (macOS test program, view rendered 5 times): a model that is the property's default value is created once (`@State` is a lazy macro now), a model passed through the view's `init`, as our factories do, is created 5 times and SwiftUI keeps the first. So "view model inits only store and bind" is a requirement of the pattern (goes into the ADR and the rule); an init that must do real work means creating the model in `.task`.
- Private bookkeeping that no view reads (e.g. `confirmedDeletion`) is `@ObservationIgnored`.
- Both view models are migrated (AC #2 asks for one): they share the use case, so migrating only one leaves the other consuming the stream from an ObservableObject.

### Phase 3: rules, ADR, estimate
- ADR 0074: AsyncStream + @Observable. Rejected: OpenCombine; SkipModel's ObservableObject (publishers limited to Failure == Never); `some AsyncSequence<Element, Never>` (needs iOS 18); the two alternatives in phase 1.
- `ios/AGENTS.md` (Swift rules), `swift-style.md` (State, example) and `swift-correctness.md` (state ownership): new and migrated view models use @Observable; the rest stay ObservableObject until KEEP-134 to 136.
- Notes: streams, sinks, view models and @Injected view models per package, with an effort estimate. Tags needs no @Injected -> init(deps:) conversion, so that cost is estimated separately from the other packages.

## Failure paths
- Database read fails: ObservedQuery logs it (`Logger.error`) and publishes nothing; the list keeps what it shows (unchanged behavior). The stream has no error case.
- Consumer cancelled (screen closed): the loop ends and the subscription is released; routine, no log, no UI.
- Create / rename / delete errors: existing alerts, logging and trackError, untouched.
- No new UI.

## Tests per AC
- #1: SQLiteStore `TagRepositorySQLiteImplTests`: current value and later writes arrive; cancelling the consuming task ends the loop and nothing arrives after it. Integration test for the bridge: values arrive, cancelling the subscription cancels the stream.
- #2: both Tags view-model test files adapted (`waitUntil` on properties); new tests: cancelling `observeTags()` terminates the stub stream and later values don't change the view model; observing again picks up the current list. `grep "import Combine"` in the two view models finds nothing.
- #3: review of the rule and ADR diff.
- #4: table in the notes.
- #5: `fastlane build`, `test_all`, `lint`; also `build_ui_tests`, the Tags UI tests and `cloud_tests` (two screens change their state ownership). No visual change, so no new screenshots.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-12-20: plan approved by the user, including both Tags view models, the measured @State result and @ObservationIgnored for private bookkeeping.
<!-- SECTION:NOTES:END -->
