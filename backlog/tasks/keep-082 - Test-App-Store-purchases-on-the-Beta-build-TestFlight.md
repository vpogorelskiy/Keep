---
id: KEEP-082
title: Test tip purchases on the Beta build (TestFlight)
status: To Do
assignee: []
created_date: '2026-11-12T06:37:00Z'
updated_date: '2026-12-16T20:26:00Z'
labels:
  - testing
milestone: m-3
dependencies:
  - KEEP-105
priority: high
type: task
project: ios
ordinal: 59000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
KEEP-105 replaced Premium with voluntary tips: three consumable in-app purchases and a "€0.99 × n" quantity purchase on the Support Keep sheet (ADR 0045). The Beta build talks to the real store in the sandbox, but the TestFlight sandbox returns no products until the Paid Apps Agreement is active.

### Prerequisites (account side)

1. The Paid Apps Agreement shows **Active** under Business in App Store Connect.
2. The Beta app (`com.vpogorelskiy.keep.beta`) has three **consumables**: `com.keep.beta.tip.1` "Small tip" (€0.99), `.10` "Helpful tip" (€9.99) and `.50` "Big thanks" (€49.99), or the nearest price points, each with a price, a display name, a description that says the tip unlocks nothing, and a review screenshot. The old `com.keep.beta.premium.*` products are removed from sale. The production app gets the same set under `com.vpogorelskiy.keep.tip.*` (KEEP-105 DoD #5).

### What to check

On a TestFlight build made with `fastlane beta`, with a Sandbox Apple Account:

- Settings › Support Keep, About › Support Keep and the Overview support card open the sheet; it lists the three tiers with the App Store Connect prices in the account's currency.
- Buying a tier ends on the thank-you state; buying it again works (consumables can be bought any number of times).
- The "€0.99 × n" row: the system sheet shows quantity n and the total, and one purchase charges it.
- Cancelling the system sheet returns to the tiers with no message.
- Ask to Buy (a sandbox child account, or Sandbox › Ask to Buy in Settings): the sheet shows "Waiting for approval"; approving later finishes the transaction in the background (`Transaction.updates`) and the support card no longer shows.
- An interrupted purchase (Sandbox › interrupted purchases) is finished on the next launch.

### If the sheet shows "Tips aren't available right now"

The store answered without these products, or the request failed. Check the agreement, the product IDs and their metadata (allow up to a day after changes), the network and the device's sandbox account.

### Notes

- The Beta build asks for the `com.keep.beta.tip.*` IDs (`BETA_STORE`, passed by Fastlane); no code change is expected.
- Background: ADR 0045, KEEP-105 notes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The Paid Apps Agreement is active.
- [ ] #2 The Beta app has the three `com.keep.beta.tip.*` consumables (1, 10, 50) and no Premium products on sale; the production app has `com.vpogorelskiy.keep.tip.*`.
- [ ] #3 On a TestFlight Beta build, the Support Keep sheet lists the three tiers with the App Store Connect prices.
- [ ] #4 A sandbox purchase of a tier, and of the €0.99 × n row with n > 1, ends on the thank-you state; a tier can be bought again.
- [ ] #5 Cancel returns to the tiers; Ask to Buy shows Waiting for approval, and a later approval is finished in the background.
- [ ] #6 An interrupted sandbox purchase is finished on the next launch.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
