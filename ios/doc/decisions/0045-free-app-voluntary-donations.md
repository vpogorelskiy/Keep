# 0045. Free app with voluntary donations (consumable IAPs) (2026-11-27, KEEP-105)

Status: Accepted. Supersedes 0034.

**Decision:**
- Keep is free. There is no Premium, no paywall; every feature works for everyone, Siri and App Intents included.
- People can leave a tip from the **Support Keep** sheet: three consumable in-app purchases
  (`com.vpogorelskiy.keep.tip.{1,10,25}`: Small tip $0.99, Helpful tip $9.99, Big thanks $24.99; the
  top tier was $49.99, `tip.50`, until KEEP-165 lowered it before release).
  Tapping one selects it; a stepper multiplies it, and the Tip button buys the selection `n` times
  with `Product.PurchaseOption.quantity(n)` (1–10) in one purchase. A tip unlocks nothing; a verified
  one sets the device-local `hasDonated` flag, which only hides the support card.
- The sheet opens from Settings › Support Keep, About › Support Keep and a **one-time support card** on
  Overview (30 transactions added on this device, 14 days since the count started, never after a tip,
  never in a launch that asked for the system review prompt; shown once).
- **Naming:** code says "donation" (`DonationService`, `DonationViewModel`, `donation_*` events); the UI
  and the product IDs say "tip" and "Support Keep".
- **Layering, kept from 0034:** the UI works on plain values (`DonationOption`), never StoreKit's
  `Product`. `StoreKitDonationService` sits on a `DonationStore` seam so its logic is unit tested; it
  listens to `Transaction.updates` from `AppLaunchTasks` and finishes donations StoreKit delivers later
  (Ask to Buy, interrupted purchases).

| Build | Donation service | Products |
|---|---|---|
| Debug, UI tests | `MockDonationService` (`USE_MOCK_IAP`), outcome from `-dev.mock.donationOutcome` | Fixed `Products.storekit` prices |
| Beta (TestFlight) | `StoreKitDonationService`, sandbox | `com.keep.beta.tip.*` (a separate App Store Connect app) |
| Release | `StoreKitDonationService` | `com.vpogorelskiy.keep.tip.*` |

The prefix is the `KEEP_TIP_PRODUCT_PREFIX` build setting of the configuration (ADR 0060, which replaced
the `BETA_STORE` compile flag).

`ALLOW_IAP_BYPASS` keeps its name and still gates the Developer section in Debug and Beta, though it no
longer bypasses any purchase.

**Why:**
- Product decision (user, 2026-11-20): Keep is free, with no ads and no paid features. There is no
  licence to check, restore or keep alive, and no paying customers to migrate (the app wasn't on the App
  Store yet). Tips are the one way to support the developer.
- App Review: tips to the developer are digital purchases (3.1.1) and must go through IAP; "donations"
  are only for approved nonprofits (3.2.1(vi)). So the user-facing word is "tip". In code "donation"
  reads better and doesn't collide with About › Support.
- `SKStoreReviewController` can't be extended, and a custom prompt in front of it goes against 5.6.1. A
  separate, one-time card after real use asks once, at a moment the user has seen the app's value.

**Rejected alternatives:**
- *An external Stripe (or similar) link:* external purchase links are allowed only on the US storefront;
  in the EU they need an entitlement, a commission and Apple's warning sheet.
- *Apple's `StoreView` / `ProductView`:* quick, but they don't follow the design system and can't be fed
  by the mock, so Debug and UI tests would show "unavailable".
- *Custom amounts through the Advanced Commerce API:* it needs a server to sign each purchase request,
  and Keep has no server (product principles). The quantity purchase covers "choose an amount" within
  plain IAP.
- *Keeping a paid Premium unlock (0034):* see Why.
- *Renaming `ALLOW_IAP_BYPASS` now:* it touches the project's build settings and the Fastfile's beta lane
  for no behavior change; left for when the Developer section is reworked.
- *"Donate" in user-facing text:* see Why (3.2.1(vi)).
- *"Support" as the code's base word:* collides with About › Support (Contact us, Share Keep).
- *A supporter badge or perk:* tips would then unlock something, which turns them into a purchase that
  needs restoring across devices.

**Consequence:**
- New entry points open the same sheet with `.donationSheet(isPresented:source:)` and a new
  `AnalyticsDonationSource` case.
- `hasDonated` is per device and not restored; reinstalling may show the support card once more.
- Changing tiers means new consumables in both App Store Connect apps, `Products.storekit` (app and test
  copy) and `DonationProductId`.

**Update (2026-12-14, KEEP-178): a release switch for tips.** The App Store Connect account had no Paid
Apps Agreement to sign while Apple processed a change of country, so the tip products couldn't be
submitted and `Product.products` returned nothing: Support Keep would have opened onto "unavailable",
which App Review can reject (2.1). The first in-app purchases have to go out with an app version anyway.
So 1.0 ships with tips off and the next version turns them on.
- `KEEP_TIPS_ENABLED` (`Config/*.xcconfig`, ADR 0060): Debug YES, Beta YES (TestFlight shows the
  sandbox products as soon as the agreement is active), Release NO for 1.0. Info.plist passes it on as
  `KeepTipsEnabled`; `DonationAvailability` reads it, and `DonationService.isAvailable` reports it. A
  missing or unusable value counts as off and is logged; `archive` refuses an empty one.
- When off, the entry points are **hidden, not disabled**: Settings › About › Support Keep and About ›
  Support › Support Keep (`SupportKeepEntry`), and the Overview support card. The support card's count
  (`supportCardCountingSince`) still starts, and the card isn't recorded as shown, so people who used 1.0
  see it the first time Overview appears after tips are on.
- The mock service (Debug, UI tests) is off with `-dev.mock.donationOutcome off`.
- The `Transaction.updates` listener runs as before; without products it gets nothing.
- *Rejected: deciding at runtime from `Product.products` being non-empty.* It can't turn tips on by
  itself (the first purchases need a new version anyway), it makes Settings rows depend on the network in
  an offline-first app (rows appearing late or missing offline), and it's harder to test.

To turn tips on for a release: set `KEEP_TIPS_ENABLED = YES` in `Config/Release.xcconfig`, put the tip
paragraph back into every `fastlane/metadata/*/description.txt` (`fastlane/TIPS_DESCRIPTION.md` has the
text and says where), put the tips paragraph back into the review notes
(`fastlane/metadata/review_information/notes.txt`; the same file has it, KEEP-181), finish the three tip
products in App Store Connect (`upload_tips`) and attach them to the version when submitting, and mention
Support Keep in What's New. In App Store Connect › App Privacy,
add Purchases › Purchase History (Analytics; not linked to the user, not used for tracking) before that
version goes out: tip purchases reach Analytics through `donation_finished` and Google's purchase tracking,
and the 1.0 answers leave it out because 1.0 sells nothing (KEEP-161).
