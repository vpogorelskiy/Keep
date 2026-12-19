---
id: KEEP-053
title: Categories refinement
status: To Do
assignee: []
created_date: '2026-11-08T14:15:00Z'
updated_date: '2026-12-16T20:27:00Z'
labels:
  - tech
milestone: m-5
dependencies:
  - KEEP-010
references:
  - 'PR #29 (private history)'
documentation:
  - ios/doc/decisions/0027-category-deletion-undo.md
  - ios/doc/UI_STRUCTURE.md
priority: low
type: enhancement
project: ios
ordinal: 48000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-010 (B09 Categories, PR #29): the Advisory findings of its code review, none of which block the PR. Items the review raised that were fixed in the PR are left out. Paths are under `ios/Packages/`. Do this after PR #29 merges, since it touches the same files.

### 1. Type design
- `CategoryDeletionViewModel` (Features/Categories, Presentation/ViewModels): `movesTransactions` and `destinationId` model one choice as two fields, so "move, but no destination" and a stale destination while uncategorized are both representable. Use one enum, e.g. `move(to:)` / `uncategorized`.
- `CategoryDeletionUseCase.execute(id:destinationId:)` (CategoriesApi): `nil` means "leave uncategorized", which reads like a forgotten argument. Reuse the same enum as the parameter.
- `CategoryDeletionSnapshot`: `category` duplicates the first of `categories`, and nothing records that `categories` is ordered parents first, which `undo` relies on. Store only `categories` and derive `category`, or document the order.
- `CategoryDeletionPreview`: `defaultDestinationId` can name an id outside `destinations`. Derive it or hold the element.
- `TransactionBatchOperation.reassignCategory` (CoreDomain): two adjacent `String?` parameters that compile when swapped. A small value type, e.g. `CategoryLinkChange(from:to:)`, prevents that. Do it only if it stays simple.
- `Toast` (CoreUI, DesignSystem/ToastView): `actionTitle`, `actionAccessibilityIdentifier` and `action` are independent optionals, so a title without an action is a dead button. Group them into one `Action`.
- `ParentCategoryPickerConfiguration` (CategoriesApi): nothing ties `selectedId` or `type` to `categories`. Document that the form supplies filtered choices, or derive `type`; add `Sendable`/`Equatable` like its sibling `CategorySelectionListConfig`.
- `CategoriesListIdentifiers` (Categories, CategoriesListView): the row closure isn't `@Sendable`, which will fail under Swift 6. `title`, `analyticsScreen` and `identifiers` on the internal `CategoriesScreen` init always travel together; consider one presets value (`.manage`, `.deletionDestination`).
- Naming: `CategoryDeletionUseCase` doesn't follow the `{Verb}{Entity}UseCase` rule and bundles preview, execute and undo. Rename it, or record the exception in the category-deletion ADR. Splitting it needs a shared guard so a deletion and an Undo can't overlap.

### 2. Dead code and leftovers
- `CategoriesViewModel.deleteCategory(id:)` and its `deleteCategoryUseCase` are unused. It deletes without moving transactions, so a future caller would orphan them. Removing it also removes the only code that sets `.error`, whose Retry can never do anything because `loadCategories()` returns early once subscribed. Remove all of it, or make Retry resubscribe.
- `AddCategoryViewModel.save` (and `deleteCategory`, if kept) show raw `error.localizedDescription`. Use a localized fallback and keep the detail in the log.
- `AddCategoryViewModel.setSelectedParentCategoryId` silently ignores a rejected parent. Log it at debug level.
- `CategoriesScreen` reads `Container.shared.categoryDeletionFeedback()` directly. Pass it in from the views factory.
- `CategoriesListView.apply` reconfigures every surviving row on every update, including each search keystroke. Diff the rows again, or confirm the cost is fine on a long list.
- `BaseUITest.tapEditButton` now targets the Reorder button. Rename it or inline it.

### 3. Tests
- `CategoryDeletionUseCaseTests`: opposite-type destination, missing category, overlapping operations (`operationInProgress`, and that the guard resets after a failure), a failing rollback (`recoveryFailed`), a failure inside the transaction batch, a failing Undo, and Undo restoring only the missing categories.
- `CategoriesViewModelSelectionTests`: deeper nesting (`a -> b -> c`: excluding `a` or `b`), and an excluded id of the opposite type.
- `CategoriesViewModelTests`: a new view model restores the collapsed state from the same defaults; moving a child before a top-level category and the reverse are rejected; replace the fixed `Task.sleep` waits with waits on `$state`.
- `AddCategoryViewModelTests`: a double `save()` creates one category, `.income` is persisted, `parentPickerConfiguration` is empty when the parent can't change, `clearError()` returns to editing.
- `TransactionRepositorySwiftDataImplTests`: a matched `reassignCategory` is saved to Automerge and a skipped one isn't.
- `SwiftDataVersioningTests`: a real V1 store with a colored category opens at V3, and `DefaultCategories.json` still seeds without `color`.

### 4. Comments
- `CategoriesListView` `makeLayout`, above `itemSeparatorHandler`: also describe hiding the bottom separator at a card's end.
- `showsCollapse(itemId:)`: chevrons appear only on roots with subcategories.
- `SwiftDataStoreMigrationPlan` header still says "cover the V1 → V2 path"; make it version-neutral.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The deletion choice is one value in CategoryDeletionViewModel and the use case; 'move without a destination' can't be represented
- [ ] #2 CategoryDeletionSnapshot and CategoryDeletionPreview have no redundant or contradictory fields, and the parents-first order Undo relies on is enforced or documented
- [ ] #3 Each remaining type-design item (reassignCategory parameters, Toast action, ParentCategoryPickerConfiguration, CategoriesListIdentifiers) is done, or the reason for skipping it is in the task notes
- [ ] #4 CategoryDeletionUseCase follows the naming rule, or the exception is recorded in the category-deletion ADR
- [ ] #5 CategoriesViewModel has no unused delete path, and no Retry that can't do anything
- [ ] #6 AddCategoryViewModel shows localized save errors in all 20 locales and logs rejected parent selections
- [ ] #7 CategoriesScreen no longer reads Container.shared for the deletion feedback
- [ ] #8 List row reconfiguration is limited to changed rows, or the notes record why reconfiguring all is fine
- [ ] #9 The tests listed in the description exist and pass; CategoriesUITests has no helper named for the removed Edit button
- [ ] #10 The comments listed in the description match the code
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
