---
id: KEEP-198
title: >-
  Form factories return one view model owner instead of a view and a router
  context
status: To Do
assignee: []
created_date: '2026-12-23T20:48:00Z'
updated_date: '2026-12-28T08:55:00Z'
labels:
  - tech
  - ios
  - skip-branch
milestone: m-4
dependencies:
  - KEEP-135
  - KEEP-136
priority: low
ordinal: 142000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-135 (review discussion). The form factories (`buildAddAccountView`, `buildAddCategoryView`, `buildEditCategoryView`, `buildAddFavoriteView`, `buildAddTransactionView`, ...) return a `*FormViewResult`: the screen inside an `AnyView`, plus the same view model again as a `*FormContext` that AppUI's router modifier (`.accountFormRouter(path:context:)`, `.categoriesRouter(path:)` etc.) calls when a pushed picker returns a choice. AppUI can't import the feature's view model, hence the second reference. The two references must be one instance, so AppUI needs host views (`AccountFormHost`, `CategoryFormHost`, `FavoriteFormHost`, `TransactionFormHost`) that keep the first pair in `@State` while the factory runs again on every host init. Building the pair in a view `body` sends picker choices to a view model nobody shows.

### Goal
Remove that coupling: the factory hands out one owner, and the screen is derived from it, so there is nothing to keep in sync. These hosts are a workaround to drop, not a pattern to repeat. Option to evaluate first (recommended): the factory returns only the context (the view model) and a second call `buildView(for: context)` makes the screen. The host stores one object. Alternative: picker results travel as `ViewAction`s through the environment's `.actionHandler` and the form listens for them, so the router needs no reference to the view model (a bigger rewrite of the picker flows). Decide in the plan, with the rejected one in an ADR.

### Notes
- Depends on KEEP-135 (introduces `AccountFormHost` and `FavoriteFormHost`) and KEEP-136 (introduces `ios/Packages/App/AppUI/Sources/AppUI/Presentation/Views/CategoryFormHost.swift`, used by `CategoriesRouterModifier`). Touches AppUI, the Accounts, Categories, Favorites and Transactions factories, `navigation.md`, `swift-correctness.md` (the host line) and ADR 0074's KEEP-135 update.
- Today's pattern is documented in `.claude/rules/ios/navigation.md` (Feature module views factory pattern).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each form factory exposes one owner (view model or context); no `*FormViewResult` carries the same view model twice
- [ ] #2 The host views (account, category, favorite, transaction) no longer need a pair kept in `@State`, or are gone; a picker's choice still reaches the form that is on screen
- [ ] #3 Unit tests of the changed packages and the UI suites for the four forms and their pickers pass; light/dark screenshots unchanged
- [ ] #4 navigation.md, swift-correctness.md and ADR 0074 describe the new pattern, with the rejected alternative in an ADR
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
