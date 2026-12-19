---
id: KEEP-066
title: CSV Import refinement
status: To Do
assignee: []
created_date: '2026-11-09T20:41:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - data
milestone: m-5
dependencies:
  - KEEP-059
references:
  - >-
    ios/Packages/Features/Export/Sources/Export/Domain/UseCases/ImportAnalyzer.swift
  - >-
    ios/Packages/Features/Export/Sources/Export/Presentation/ViewModels/ImportFlowViewModel.swift
  - ios/Packages/Services/Storage/Sources/Storage/CSV/CSVParser.swift
  - 'PR #38 (private history)'
priority: low
type: enhancement
project: ios
ordinal: 54000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Advisory findings from the two reviews of PR #38 (KEEP-059). None is a known bug today. They tighten the types, error messages, performance and test coverage of CSV export and import.

## Type design
1. `CSVParser.Result.errors` is `[CSVParserError]`, but `emptyFile` and `missingRequiredColumns` are never collected there, so `ImportAnalyzer.issue(from:)` needs a `compactMap`. Use a dedicated row error type.
2. `CSVParser.Result` has a lenient public init that defaults `header`, `delimiter` and `records`, and it makes `CSVParser.Constants` public. Drop the defaults or make the init internal; consider a `Delimiter` enum.
3. `ImportAnalysis.units` and `.summaries` are parallel arrays that get zipped. Hold one array of pairs, or put the summary on `ImportUnit`.
4. `ImportPreview` carries derived data that `execute` discards when it re-analyzes `contents`, so the two can disagree if data changes between Review and Import. Use the preview's units, or document `contents` plus `options` as the only inputs. Give unit ids their own type.
5. `ImportFlowViewModel` state is independent flags (`phase == .result` with `result == nil` is representable). Move progress, cancelling and result into `Phase`, and replace the optional `duplicateChoice` with an explicit skip all, import all or mixed value.
6. `ExportSummary` and `ImportPreview` keep `firstDate` and `lastDate` as two optionals. Use `ClosedRange<Date>?`. Consider one `summary(range:)` and `execute(range:)` instead of the paired `All` and `from:to:` methods.
7. `ImportFileProblem` stores localized text. Store a reason and localize in the view, so the picker failure doesn't need a fake error.
8. `ImportFlowViewModelDeps.uiTestImportFileURL` is a test hook in a production protocol, and its getter writes a file on every read. Make it a method or an optional file source that only AppUI sets.

## Error reporting
9. Repository errors during preview are shown as "file unreadable", and `readContents` drops the real cause with `try?`. Log the cause and add a separate storage failure message.
10. Temporary file cleanup uses `try?` with no log (`ExportTransactionsViewModel`, `ImportFlowViewModel`). These files hold the user's financial data, so failures should be logged.

## Navigation
11. Done closes the flow after a fixed 150 ms delay in `ImportTransactionsScreen`, and `try?` on the sleep means a cancelled task dismisses at once. Trigger the dismiss when Review has actually popped.

## Performance and SDK
16. `ImportAnalyzer.findDuplicates` copies the whole `usedIds` set for every unit, which is quadratic when re-importing a large export where most rows are duplicates. Keep a small set for the current unit and merge it when the whole unit matches.
17. `ImportDuplicatesScreen.details` joins `Text` values with `+`, which is deprecated in the iOS 26 SDK, and uses `foregroundColor`. Use one `Text` with an `AttributedString` or interpolation, and `foregroundStyle`.

## Tests
12. A split parent with the same amount, date and account isn't offered as a duplicate match; the `candidateRange` boundaries.
13. A slow earlier export summary can't overwrite a newer one after a quick period change.
14. `loadPreview` resets options and result on a new file; a second `startImport` while importing does nothing.
18. A category that can't be removed during rollback reports `.rollbackIncomplete`.
19. Import progress: with staged and saved callbacks, `current` never decreases and ends at the total; `ImportFlowViewModel.progress` follows the events.
20. Split units in duplicate choices: `mixedDuplicatesCounts` counts a whole split, and a fully duplicated split can be imported anyway.
21. The exported file's name matches `summary(...).fileName` for the same range.

## Comments
15. The comment on `MockExportUseCase.summaryAll` in `ExportTransactionsViewModelTests` describes view model behavior. Move or delete it.
22. The doc on `Written` in `ImportTransactionsUseCaseImpl` mentions only Cancel, but a failed run uses it too.
23. The doc on `relaunchForDataSharing` in `ImportTestCSV.swift` says demo data, but `fixture` can be `nil`.
24. The doc on `ImportTransactionsUseCaseImplDeps.defaultCurrencyCode` omits its use as a display fallback in `ImportAnalyzer`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each of the 24 items in the description is either done or closed in the notes with a reason
- [ ] #2 CSV export and import behave as before, with no change to the approved screens
- [ ] #3 Unit tests of every touched package pass and the ExportImportUITests suite passes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
