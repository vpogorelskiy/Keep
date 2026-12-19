---
id: KEEP-069
title: Storage recovery refinement
status: To Do
assignee: []
created_date: '2026-11-11T09:46:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - sync
  - data
milestone: m-5
dependencies:
  - KEEP-064
references:
  - ios/doc/decisions/0033-blocking-recovery-instead-of-journal.md
  - 'PR #41 (private history)'
priority: low
type: enhancement
project: ios
ordinal: 58000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-ups to KEEP-064 (PR #41). They come from the Advisory findings of the PR review (2026-11-11), one pre-existing race the review found, and a retry the recovery screen still lacks. None of them blocked the merge.

### Retry when the network comes back

While the recovery screen shows a file that can't be opened (for example a file iOS evicted, opened in airplane mode), nothing retries until the user taps Try Again or leaves and reopens the app. Watch reachability with `NWPathMonitor` while the screen is up, and retry silently when the path becomes satisfied, the same way the foreground retry does: no alert, and the screen closes on success. Pause it like the foreground retry while an action or a picker is running. `AutomergeStorePremiumCoordinator` owns retries.

### Correctness

1. **Stale re-check result** (`AutomergeStoreImpl.recheckOpenSharedFile`). `ctx` is captured before `await checkOpenFile`. A user-chosen open can replace the document during the await, and a `.lost` result about the old file would then close the new one. After the await, check that `context` is still the same document (and availability still `.available`) before applying the result or storing `verifiedModificationDate`.
2. **Rollback can delete an unreadable local file** (`AutomergeStoreImpl.adoptRebuiltDocumentLocally`). `previousData` comes from `try? Data(contentsOf:)`, which is nil both when there was no file and when it couldn't be read; the rollback then removes the file. Check `fileExists` first, and log a failed rollback at error level instead of `try?`.
3. **Pre-existing race on `cancelCurrentOpen`** (`AutomergeStoreImpl`, unchanged from main). The closure is written by `runCancellableOpen` off the main actor and read by `cancelOpening()` on it, without a lock. Overlapping opens also clear each other's handle, so Cancel can do nothing. Keep it in an `OSAllocatedUnfairLock`, and let the `defer` clear it only when it is still this open's handle (token or generation counter).

### Type design

4. **`DocumentVersion` instead of raw `Data`** for `documentVersion` / `markReflected(_:)` (`CloudSharingConfigurable`) and `ReflectedHeadsStoring`. An opaque struct with an internal initializer from heads stops arbitrary bytes being recorded as reflected. Note: `resyncAfterFailedWrite` passes `Data()` to forget heads; give that its own call (`forgetReflected()`).
5. **`RebuiltDocument` instead of `Data`** returned by `makeRebuiltDocument` and taken by `adoptRebuiltDocumentLocally` and `writeRebuiltDocumentToTemporaryFile` (`DocumentRebuilding`), so only rebuilt bytes can replace the local file. `saveSnapshot(_ data: Data)` stays as it is.
6. **`SyncWriteGate.Access.refusing`** takes any `DocumentAvailability`, so `.available` could be stored. Take a `DocumentOpenError` in `refuse(because:)` and build `.unavailable(error)` when throwing.

### Docs

7. ADR 0033, "Recovery screen" bullet: it also shows when an automatic local repair fails, not only for a shared file or an expired Premium.
8. `.claude/rules/ios/storage.md`: say that `SyncWriteGate` holds writes during the launch or a user-chosen open and refuses them when no valid document is open (today it says only "refuses").
9. Developer tools footer (`DevDocumentRecoveryScreen`, `Constants.simulateFooter`): Slow Next Open applies to the next automatic open, including a Try Again, not only the next launch.

### Tests

10. **Timing-based `SyncWriteGateTests`**: `testOperations_RunOneAtATime`, `testRefuse_WaitsForTheWriteInProgress`, `testHolding_ThenRefused_WriteFailsWithoutRunning` and `testRecheckThatLosesTheFile_WaitsForTheWriteInProgressAndRefusesTheNextOne` sleep 10–20 ms to let one operation reach the gate first. Have the first operation signal that it started (expectation or `AsyncStream`) and wait for that instead.
11. **Recovery analytics mapping**: `DocumentRecoveryViewModel` tests use `NoOpAnalyticsService`, and the taxonomy test checks 1 of the 8 `AnalyticsDocumentRecoveryAction` values. Record events in the ViewModel tests (one per action), or loop over every case in the taxonomy test.
12. **Gate transitions not covered** (`WriteAccessTests.testAvailability_DrivesTheGate`): `.opening` arriving while the gate is open must hold; `.available` twice in a row must not deadlock.
13. **Coordinator retry overlap** (`AutomergeStorePremiumCoordinator.configure()`/`retry()`): no test for a retry that supersedes a running configure (two `retry()` calls plus a foreground notification with a suspending fake store); assert the configure count and that `retry()` reports the final availability.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 While the recovery screen shows a file that can't be opened, regaining network reachability retries silently and closes the screen on success; it pauses while an action or a picker runs (unit test with an injected path monitor).
- [ ] #2 A re-check result about a document that was replaced during the check doesn't change the new document (unit test).
- [ ] #3 A failed local adoption never deletes a local file it couldn't read, and a failed rollback is logged.
- [ ] #4 Cancelling an open is race-free, and one open finishing doesn't clear another open's cancel handle.
- [ ] #5 The type-design items 4–6 are done, or each is recorded as rejected with the reason in the task notes.
- [ ] #6 Docs items 7–9 are corrected.
- [ ] #7 Test items 10–13 are done; the SyncWriteGate tests no longer depend on fixed sleeps to order operations.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
