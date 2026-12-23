---
id: KEEP-153
title: Android tips through Play Billing and the in-app review prompt
status: To Do
assignee: []
created_date: '2026-12-01T12:29:00Z'
updated_date: '2026-12-23T09:57:00Z'
labels:
  - android
  - skip
  - monetization
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-146
  - KEEP-152
references:
  - https://skip.dev/docs/modules/skip-marketplace/
  - https://developer.android.com/google/play/billing/integrate
  - https://developer.android.com/guide/playcore/in-app-review
  - ios/doc/decisions/0045
type: feature
project: android
ordinal: 28000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The Support Keep sheet sells the same consumable tips on Android through Google Play Billing (ADR 0045: tips unlock nothing), and the review prompt uses the Play In-App Review API.

### Scope
- **Store layer:** SkipMarketplace (wraps StoreKit and Play Billing), or a Play Billing implementation behind Monetization's store seam; decide in the plan. The iOS StoreKit 2 code stays as it is.
- **Consumables:** every purchase is consumed (which also acknowledges it) right after it's granted. Unconsumed purchases are reconciled on launch, since Google refunds a purchase not acknowledged within 3 days.
- **Products:** create the Play Console in-app products with the same tiers and localized prices; record their IDs.
- **Pending purchases** (e.g. cash payment methods) show the existing pending state.
- **Review prompt:** the Play In-App Review API behind AppReview's seam, with the same triggers as iOS.
- **Testing:** license testers on an internal test track (needs KEEP-152).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A license tester can buy each tip tier on an internal-track build and the purchase is consumed; buying the same tier twice works
- [ ] #2 A purchase left unconsumed (app killed after payment) is consumed on the next launch; a unit test covers the reconciliation
- [ ] #3 Pending and failed purchases show the existing states
- [ ] #4 The review prompt appears through the Play In-App Review API under the same conditions as on iOS
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
