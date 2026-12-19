---
id: DRAFT-029
title: Android counterparts for Siri intents and Apple Pay automation
status: Draft
assignee: []
created_date: '2026-12-01T12:30:00Z'
labels:
  - android
  - idea
  - skip
milestone: m-8
dependencies: []
references:
  - >-
    backlog/tasks/keep-104 -
    Apple-Pay-automation-merchant-→-category-mapping-synced-in-the-Space.md
type: feature
project: android
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan; a product decision, after the first Android release.

### Context
iOS has 4 App Intents with a two-turn Siri dialog (ADR 0036) and Apple Pay automation (WalletPayments: Shortcuts automation → draft with merchant → category mapping, KEEP-104). Android has no direct equivalent, and both are iOS-only in the first Android release (KEEP-146 hides their Settings rows).

### Options to weigh
- **Fast entry:** app shortcuts (long-press launcher icon), a quick-settings tile, a home-screen widget (Glance) opening Add Transaction or voice input; Google Assistant App Actions (limited, changing).
- **Payment capture:** a share target (share a bank SMS or receipt text into Keep → regex parser → draft); a notification listener reading bank or Google Wallet notifications (needs the notification-access permission; privacy review, Play policy check).

### When promoted
Pick the options, write the ACs, and check each against the privacy principle (nothing leaves the device).
<!-- SECTION:DESCRIPTION:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
