---
id: KEEP-185
title: 'MoneyRow: accessibility-size layout so amounts never truncate'
status: To Do
assignee: []
created_date: '2026-12-15T12:06:00Z'
updated_date: '2026-12-19T14:53:00Z'
labels:
  - accessibility
  - design-system
milestone: m-4
dependencies: []
references:
  - >-
    ios/Packages/Core/CoreUI/Sources/CoreUI/Components/DesignSystem/MoneyRows.swift
  - >-
    ios/Packages/Core/CoreUI/Sources/CoreUI/Components/DesignSystem/MoneyAmount.swift
  - ios/KeepUITests/Screenshots/AccountsScreenshotTests.swift
priority: medium
type: enhancement
project: ios
ordinal: 129000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
At the accessibility text sizes (AX1–AX5) a `MoneyRow` (CoreUI `MoneyRows.swift`) keeps icon, title/subtitle and amount on one line. `AmountText` has `lineLimit(1)` + `minimumScaleFactor` but no `fixedSize`, so when the row runs out of width the amount truncates ("$2,40…") and the title collapses to one letter ("F…"). This breaks the repo rule that an amount never truncates (`.claude/rules/ios/swift-correctness.md` → Appearance). It affects every list built on MoneyRow: transactions, accounts, favorites in list mode, split rows.

Found in KEEP-183 (2026-12-15): the screenshot `AccountsScreenshotTests.test_longDefaultNameLargestText` (fixture `accounts-long-name`, AccessibilityXXXL) shows it, and the default account's star (a title glyph, about 60 pt wide at that size) adds to the pressure in that row. The user chose a separate task over capping the star or widening KEEP-183.

Direction to decide in the plan: at accessibility sizes, stack the row (amount on its own line under the title and subtitle, as iOS lists do), e.g. with `ViewThatFits` or `@Environment(\\.dynamicTypeSize).isAccessibilitySize`. Check the Penpot boards for an accessibility variant first; ask before inventing one.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 At every accessibility text size, a MoneyRow's amount is shown whole (never truncated) in transactions, accounts, favorites (list mode) and split rows
- [ ] #2 The title stays readable at accessibility sizes (more than a single letter before the ellipsis for a normal-length name), and the title glyph (default account star) stays visible
- [ ] #3 Default text sizes keep today's one-line layout unchanged (screenshots of the affected lists compared before and after)
- [ ] #4 Light/dark screenshots at AccessibilityXXXL for the Accounts list (accounts-long-name fixture) and the Transactions list checked
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
