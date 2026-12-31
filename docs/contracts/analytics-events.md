# Contract: analytics events

Event names, parameter keys and enum raw values must match on every platform, so reports combine.

- Source of truth: `shared/Core/Analytics/Sources/Analytics/AnalyticsEvent+Taxonomy.swift`.
- Guarded by `AnalyticsEventTaxonomyTests` (iOS). Changing a name or key is a breaking change for
  dashboards and for the other platforms.
- The shared space was called a budget when the sharing events were named: `share_budget` (screen),
  `shared_budget_created` and `shared_budget_left` are about the space, not the spending plan. Their
  names stay so history keeps working.
- Never send transaction contents or other financial data (amounts, descriptions, account names).
- Error reports (Crashlytics) carry only the error's domain and code plus the app's own metadata, never its
  description or other details, which can quote the user's data (`ReportableError`). On Android a crash is reported
  without the messages of its exceptions, for the same reason.
- How to add events on iOS: `.claude/rules/ios/analytics.md`.

## Consent (KEEP-114, ADR 0050)

Every platform follows the same rule:

- **Nothing is sent before the user agrees.** Analytics and crash reporting are off by default and turn
  on only after an explicit **Share**. On iOS the Firebase SDK isn't even started before that, because
  starting it already registers an installation ID with Google. Android removes the content provider that would
  start it at launch (ADR 0093).
- On first launch the app asks once, with two buttons of equal weight (Share / Not now) and nothing
  preselected. Not now is final; a "Share usage statistics" switch (About › Support) changes the answer
  at any time, effective immediately.
- **One switch covers usage statistics and crash reports.** Turning it off also resets the analytics
  instance ID and deletes crash reports not yet sent. On Android the SDK's own call leaves some behind, so the app
  deletes its files as well.
- The answer is per device (not in the space file): `not_asked` / `shared` / `not_shared`.
- No ads SDKs or advertising IDs (iOS: `FirebaseAnalyticsCore`, ad signals off; Android: the `AD_ID` permission
  removed, ad signals off), so no tracking prompt. No device identifier shared with other apps either (iOS: IDFV
  collection off); only the SDK's own random IDs.
- The answer itself isn't an event (Not now could never be sent). The question has the screen name
  `analytics_consent`, which only reaches the console: collection is still off while it's shown.

## Platform (KEEP-148)

Reports tell the two apps apart by Google Analytics' own dimension **Platform** (`iOS` / `Android`). Analytics fills
it from the app's data stream; Crashlytics lists each app by itself. Events carry no platform parameter: don't add one.

On Android the first `screen_view` events after Share are missing: Firebase starts in an app that is already open and drops
them until the app has been in the background once (ADR 0093).

Test events belong to the debug apps (`com.vpogorelskiy.keep.dev` on both platforms), never to the release id.

## Local store (KEEP-133)

A transaction list or total that stops following the store because its SQL observation failed is an
`error_occurred` (`layer: local_store`, `entity_type: transaction`, `operation: read`). The screen keeps
what it showed last. A cancelled observation (the screen went away) sends nothing.

## Home tab (KEEP-094)

Screen (`screen_view`, `screen_name`): `home`, the first tab (Favorites, This month, Balance). It
replaced the Favorites tab; `favorites_list` is now the Favorites screen pushed from Home's "All
favorites". Home's navigation (All favorites, the This month card switching to the Budget tab, the
Balance card opening Accounts) sends no events of its own: the screens it opens send their
`screen_view`. "Plan your month" on Home sends `budget_create_plan_tapped`, as Create Plan on the Budget
tab does. Errors loading the This month card use `entity_type: budget_line`, `operation: read` in
`error_occurred`.

## Recurring transactions (KEEP-077)

| Event | Parameters | When |
|---|---|---|
| `entity_created` / `entity_updated` / `entity_deleted` | `entity_type: recurring_rule` | A rule was saved (new or edited) or deleted. On iOS sent by the rule use cases, not the repository |
| `recurring_rule_scope_changed` | `scope`: `private` / `shared` | A rule moved between this device and the shared space file (the new scope). The scope follows Create as, so this is sent when an existing rule's Create as changes (Draft → Transaction: `shared`, Transaction → Draft: `private`) |
| `recurring_occurrence_created` | `created_as`: `draft` / `transaction` / `draft_fallback` | The app created a due occurrence: a draft, a normal transaction (Add automatically), or a draft because the automatic transaction wasn't valid (its account or category is gone) |
| `recurring_draft_skipped` | — | The user deleted ("Skip") a draft of a rule, so its day won't be generated again. Not sent when a draft is confirmed as a split |

Screens (`screen_view`, `screen_name`): `repeat_settings` (the Repeat sheet of Add, Edit and Copy
transaction), `recurring_rules` (Settings › Manage › Recurring), `add_recurring_rule`,
`edit_recurring_rule`. `close_tapped` is sent with `repeat_settings`, `add_recurring_rule` or
`edit_recurring_rule`.

Alerts (`alert_action_tapped`, `alert_id`): `delete_recurring_rule` (`action: delete`, from the list
swipe or Delete Recurring), `make_recurring_rule_draft` (`action: confirm`, Make Draft on the rule form
when a Transaction rule is switched to Draft), `recurring_notifications_off` (`action: confirm`, Open Settings on the "Notifications are off"
alert after turning on Remind me; Repeat sheet or rule form). Errors use `entity_type: recurring_rule` in `error_occurred`.

## Donations (KEEP-105, ADR 0045)

The app is free; people can leave a tip through consumable in-app purchases. The UI says "tip"; the
event names say "donation" (ADR 0045).

| Event | Parameters | When |
|---|---|---|
| `donation_opened` | `source`: `settings` / `about` / `support_card` | The donation sheet (Support Keep) opened |
| `donation_finished` | `tier`: `1` / `10` / `25` (the price tier; `5` and `50` were dropped before release), `quantity` (1–10; how many of that tier one purchase bought), `result`: `purchased` / `cancelled` / `pending` / `failed`, `source` as above | A purchase on the sheet ended. `pending` is Ask to Buy or a payment problem; it may still go through later, without another event |
| `support_card_shown` | — | The one-time support card appeared at the top of Overview (once per device) |
| `support_card_dismissed` | — | Its × was tapped; it never shows again |

Screen (`screen_view`, `screen_name`): `donation`. `close_tapped` and `sheet_dismissed` are sent with
`donation`. Our events never carry prices or amounts, but Firebase can record App Store purchases by itself
(`in_app_purchase`), with the price. Failing to load the products is an `error_occurred`
(`layer: presentation`, `operation: read`).

Removed with Premium (KEEP-105): the `incoming_file_classified` /
`incoming_file_action_tapped` case `invitation_requires_premium`, the incoming-file action
`join_with_premium`, and the recovery actions `renew_or_restore` and `continue_with_local_storage`.

## Tips (KEEP-084, ADR 0062)

TipKit tips (popovers at the tab bar + and the Add Transaction split button) send no events of their own.
TipKit failing to configure at launch is an `error_occurred` (`layer: presentation`, `operation: open`);
the app then runs without tips.

## Apple Pay payments (KEEP-103)

An in-store Apple Pay payment runs the app's intent through a Shortcuts automation and becomes a draft.

| Event | Parameters | When |
|---|---|---|
| `wallet_payment` | `outcome`: `saved` / `setup_check` / `amount_unreadable` / `no_account` / `no_rate` / `not_saved`; `converted`: `true` / `false` | One run of the intent. `setup_check` is the run the user starts by hand while setting up (nothing is saved). `amount_unreadable`, `no_account` and `no_rate` saved a draft the user has to finish (with several problems, the first in that order); `not_saved` means the draft couldn't be stored. `converted`: the amount was converted into the account's currency. Amounts, merchants and card names are never sent |

A draft that can't be stored is also an `error_occurred` (`layer: local_store`, `entity_type: transaction`, `operation: create`).

Screen (`screen_view`, `screen_name`): `apple_pay` (Settings › Apple Pay). `apple_pay_setup_tapped` with
`step`: `add_shortcut` / `test_shortcut` / `turn_on_automation` / `allow_notifications` is sent when a
setup step's button is tapped. Accounts that can't be read there are an `error_occurred`
(`layer: presentation`, `entity_type: account`, `operation: read`).

Alert (`alert_action_tapped`, `alert_id`): `wallet_card_account` (after confirming a payment's draft
with another account than its card's: `action: confirm` for Always Use, `cancel` for Only This Time).

Merchants (KEEP-104): screen `apple_pay_merchants` (Settings › Apple Pay › Merchants); tapping a merchant
sends `row_tapped` with `entity_type: merchant_category`. A change or removal that fails there is an
`error_occurred` (`layer: presentation`, `entity_type: merchant_category`, `operation: write` / `delete`).

Alert `wallet_merchant_category` (KEEP-104): after saving a payment's draft with an expense category its
merchant doesn't get yet: `action: confirm` for Always Use, `cancel` for Only This Time. A failed lookup
or save there is an `error_occurred` (`layer: presentation`, `entity_type: merchant_category`,
`operation: read` / `write`).

Merchant categories (KEEP-104, ADR 0053): `entity_created` / `entity_updated` / `entity_deleted` with
`entity_type: merchant_category` when a mapping is learned for a new merchant, changed, or deleted
(on iOS sent by the repository). Merchant names and categories are never sent.

## Tags (KEEP-090)

Screens (`screen_view`, `screen_name`): `tags_list` (Settings › Manage › Tags), `tags_picker` (the tag
picker over Add Transaction, Add Favorite and the recurring rule form), `delete_tag` (the sheet that
confirms deleting a tag some transactions use). `close_tapped` is sent with `tags_picker`;
`sheet_dismissed` with `delete_tag`. Tapping a tag on Settings › Tags (it opens Rename) sends
`row_tapped` with `entity_type: tag`.

Alerts (`alert_action_tapped`, `alert_id`): `new_tag` (`action: confirm`, Add on the New Tag alert),
`rename_tag` (`action: confirm`, Save on the Rename Tag alert), `delete_tag` (`action: delete`, Delete Tag
on the `delete_tag` sheet). Errors use `entity_type: tag` in
`error_occurred`. A name that another tag already has isn't an error: tags are never merged, and the
alert asks for another name.

---

© 2026 Vyacheslav Pogorelskiy. Licensed under [CC BY 4.0](LICENSE) (full text in this folder).
