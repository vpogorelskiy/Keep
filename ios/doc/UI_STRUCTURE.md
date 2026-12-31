# Keep — UI Structure

> **iOS only, kept current.** Combines general UI behavior with the iOS implementation. Update it in
> the same change as any redesign or navigation change (see `.claude/rules/ios/ui-tests.md`). Sections
> not yet touched by the Calm Native redesign may still describe the old screens.

Root: `MainTabView` — `TabView` (4 tabs: Home, Transactions, Budget, Overview + the "+" slot) + root-owned sheets (forms, voice input, Settings).

**Shared chrome (tab roots):** `TabNavigationScreen` wraps each tab in a `NavigationStack` with inline title, a **leading glass gear** (opens the Settings sheet), and per-screen trailing toolbar items.

**Shared chrome (sheets):** `BaseNavigationScreen` — `NavigationStack` with a leading close (✕) or back chevron (dismisses the sheet).

---

## Tab bar

| Tab | Root screen | Routers composed on tab |
|-----|-------------|-------------------------|
| Home | `HomeScreen` (KEEP-094) | per section: Favorites (`favoritesRouter`), This month (AppUI `BudgetsActions` handler), Balance (`accountsActionHandler`); on the screen: `favoritesPushRouter`, `accountsRouter`, transactions, categories |
| Transactions | `TransactionsScreen` | transactions, categories, accounts, voiceInput, favorites |
| Budget | `BudgetScreen` | none (the plan editor is a root-owned sheet) |
| Overview | `OverviewScreen` | overview, transactions, voiceInput, favorites, categories |

The app opens on the tab used last, also after it was swiped away in the app switcher; Home on the
first launch. The middle + slot is never restored. A notification tap opens Transactions instead (see
Transactions tab › Notification taps), and Transactions then becomes the tab used last, so the next
launch opens on it too (KEEP-088).

---

## Feature tips (TipKit popovers, iOS only; Help/HelpApi, ADR 0062)

One-time popovers pointing at features that are easy to miss (KEEP-084). At most one new tip a day; a
tip is gone for good once its action happens or its ✕ is tapped. No screen of their own and no
analytics.

| Tip | Anchor | Shown when | Gone for good when |
|---|---|---|---|
| **Hold + to speak** ("Say what you spent, like “Coffee 4.50”, and the form fills itself in.") | Tab bar **+**, arrow down | 2+ new transactions saved from the Add Transaction sheet (edits don't count) | The voice sheet is opened (hold + or its accessibility action) |
| **Split a receipt** ("Paid for several categories at once? Tap here to share the total between them.") | Split button in Add Transaction (new Expense/Income only), arrow up; on iOS 26+ always below the button | 4+ new transactions saved | A split is saved |

UI tests never show tips (`--uitesting`); screenshot tests force one on with `--ui-show-tips <id|all|none>`
(`FeatureTipsScreenshotTests`). Settings › Developer › Preview Tips shows both again at their next
trigger.

---

## Settings sheet (`SettingsSheet` → `SettingsScreen`)

Opened by the gear on every tab, at large detent; closing it returns to the same tab and scroll
position. Card layout (Calm Native, B2; Penpot page "Settings - Free"), top to bottom:

Order (KEEP-114): Manage, General, Data sharing, Transactions, Privacy, About, then Erase data (Penpot "Settings - Free" › "Settings / {Light|Dark} — Section Order").

| Section | Rows | Behaviour |
|---------|------|-----------|
| Header card | App icon, name, "Version 1.4 (212)" (version and build) | Push About |
| Manage | Accounts, Categories, Currencies, Tags (tag count as value), Recurring (rule count as value; Penpot "Settings / {Light\|Dark}") | Push inside the sheet. Accounts is also reached from Home's Balance card (KEEP-094); inside the sheet, add/edit account pushes on the sheet's stack instead of opening another sheet |
| General | Appearance, Default currency, Date format, First day of week, App language, Voice input language | Show the current value; push a picker (Date format and First day of week: picker sheet). First day of week: System default (the device's day as subtitle) and the seven days; stored on this device only (Penpot "First Day of Week Picker") |
| Data sharing | Shared access (Enabled while the app syncs to a linked file, Disabled while it uses its own storage; iCloud's sharing status isn't shown in 1.0, KEEP-091/KEEP-188), Export transactions, Import transactions | Push inside the sheet |
| Transactions | Add default categories, Apple Pay (iOS 27+ only) | Add default categories runs in place (no chevron) after asking, confirms with a toast. Apple Pay pushes the Apple Pay screen (below) |
| Privacy | App lock (toggle), Require (only while on) | Free. The App lock toggle asks for Face ID / Touch ID / the passcode before it changes; a cancel leaves it. Require shows Immediately / After 1 minute / After 5 minutes and pushes the **Require** picker (checkmark, pops on select). Footnote names the method; without a device passcode the toggle is disabled and the footnote says to set one. |
| About | Support Keep, Rate app | Support Keep: the donation sheet over Settings (below); hidden when the build has tips off (`KEEP_TIPS_ENABLED`, Release 1.0; ADR 0045). Rate app: the App Store's write-a-review page (`AppLinks.writeReview`, `↗`); `requestReview()` stays only for the automatic prompt |
| Erase data | — | Own destructive card, behind a confirmation alert |

Developer rows appear in Debug and Beta builds (`ALLOW_IAP_BYPASS`): Add Transactions, Space File Recovery, Data Store Inspector (per-store file facts, entity counts incl. tombstones and content checksums, KEEP-176) and Preview Tips (the tips show again at their next trigger, ADR 0062); Debug also shows the design system gallery.

**Global alerts:** opening a `.keep` file URL shows a destructive confirmation before loading the file.

### Apple Pay (`ApplePaySetupScreen`, pushed from Settings › Transactions › Apple Pay)

iOS 27+ only (KEEP-103, ADR 0046). Penpot: page "Apple Pay" › "Apple Pay / Light|Dark" (new user) and
"Apple Pay / Light|Dark — Connected".

| Section | Content | Behavior |
|---|---|---|
| Intro | One paragraph | Only until Cards appear |
| Cards | One row per card Wallet sent a payment from (by name, A–Z): card name, its account or "Default account", ↕ | Shown after the first payment. A menu picks the account (Default account + every account); the footer says Wallet's card names can differ from the app's, so each card is assigned by hand |
| Merchants | One row: cart icon, "Merchants", how many merchants have a category, › | Shown after the first payment (also with none learned, KEEP-104). Pushes Merchants (below); the footer says the category is filled in per merchant and shared with the space |
| Set up | Add the shortcut, Run the shortcut manually, Turn on the automation, Allow notifications, First payment logged | Every step shows its explanation and button, also when done (to redo it after the shortcut or automation was deleted): **Add** / **Add Again** opens this build's iCloud link (disabled when the build has none), **Open** / **Open Again** opens Shortcuts (Run manually) or its Automation page (Automation), **Allow** asks for notifications, or opens the app's Settings page when they were turned off; once allowed, that step shows only its title and tick. The Run manually explanation is a warning until done. Footer: only in-store payments are logged |

"Add" and "Automation" are ticked when tapped (Shortcuts can't be read); "Run manually" and "First payment" by
runs of the intent, also while the screen is open; the screen reloads when the app becomes active.

Confirming an Apple Pay payment's draft (Edit draft form) with another account than its card's (the
assigned one, else the default) asks after the save, before the form closes: "Always use <Account> for
<Card>?" — **Always Use** assigns the card to that account, **Only This Time** leaves it. Drafts without a
card (Siri, recurring) never ask.

After that question (or instead of it), saving an Apple Pay draft as an expense with a category its merchant
doesn't get yet (none, or another one) asks "Always use <Category> for <Merchant>?" (KEEP-104, ADR 0053):
**Always Use** fills that category into the merchant's next Apple Pay drafts, for everyone in the space;
**Only This Time** changes nothing. The message says what the merchant gets now, if anything. A split, a
confirm from the list, or the merchant's own category never ask.

### Merchants (`MerchantCategoriesScreen`, pushed from Settings › Apple Pay › Merchants)

KEEP-104, ADR 0053. Penpot: page "Apple Pay" › "Merchants / Light|Dark" and "Merchants / Light|Dark — Empty".

| Element | Content | Behavior |
|---|---|---|
| List | One row per merchant (as Wallet sent it, sorted by name): category icon, merchant, category name or "No category" (its category was deleted), › | A row pushes the category picker (expense categories, with New Category); the pick replaces the merchant's category. Swipe left removes the merchant (no confirmation: the next confirmed payment asks again). A failed change or removal shows a toast |
| Footer | "Swipe left to remove a merchant…" | |
| Empty state | Cart, "No merchants yet", how merchants are learned | When no merchant has a category yet |

### About (`AboutScreen`, pushed from the Settings header card)

Header: app icon, name, version (long press copies it). Cards, top to bottom:

| Section | Rows | Behaviour |
|---------|------|-----------|
| Support | Support Keep, Contact us, Share Keep, Share usage statistics (switch) | Support Keep: the donation sheet over Settings; hidden when the build has tips off. Contact us: Mail via `mailto:` with app and device details; without a mail app the address is copied (toast). Share Keep: system share sheet with the App Store link. **Share usage statistics** (KEEP-114, ADR 0050) shows the answer to the first-launch question and changes it right away, for Analytics and crash reports together; the footnote under the card says what's never included |
| Legal | Privacy policy, Terms of use | Open the browser (`↗`). Privacy policy: the page for the app's language. Terms of use: Apple's standard EULA |
| Acknowledgements | Icons by Icons8, Open-source libraries | Icons8: opens icons8.com (required attribution for the category and account icons). Open-source libraries: push → list of libraries with their license → push → license text |

Links live in `AboutLinks`, the legal ones and the App Store page in `AppLinks` (Assets); the library list and license texts in `Resources/Licenses/` of the About package. The privacy policy opens `docs/legal/privacy-policy.<language>.md` of the public repository in the app's language, in English when there's no translation. The App Store id is never in code: it's the `KEEP_APP_STORE_ID` build setting (`Config/Shared.xcconfig`), which Info.plist passes on as `KeepAppStoreID`; `fastlane release` refuses its `0000000000` placeholder.

---

### Support Keep — donation sheet (`DonationScreen`, Monetization; Penpot page "Support Keep")

A sheet of its own over the Settings sheet (`.donationSheet(isPresented:source:)`; the navigation
rules' exception, ADR 0045), opened from Settings › Support Keep, About › Support Keep and the
Overview support card. A build with tips off (`KEEP_TIPS_ENABLED = NO`, Release 1.0) hides all three. The UI says "tip"; the code says "donation". Close (×) top left.

| State | Content |
|-------|---------|
| Default | Heart hero, "Support Keep", subtitle; the tiers Small tip (heart), Helpful tip (star), Big thanks (gift) with the store's prices. Tapping a row only selects it (accent outline and a filled checkmark; the others show an empty circle); Small tip is selected at first. "Choose amount": "Your tip", "<selected price> × n" with a stepper (1–10, starts at 1) and **Tip €0.99** (the total), the only control that buys; footnote that tips unlock nothing |
| Loading | The same layout with placeholder prices; buttons disabled |
| Purchasing | A spinner in the Tip button; the other tiers and the amount card dimmed; nothing can be selected |
| Pending | "Waiting for approval" card above the tiers (Ask to Buy) |
| Failed | "The tip didn't go through" card above the tiers; nothing charged |
| Unavailable | "Tips aren't available right now" card with **Try Again** instead of the tiers |
| Thank You | Large heart, "Thank you!", **Done** closes the sheet |

---

## App lock — `AppLockScreen` and `PrivacyCoverView` (AppLock package)

Shown in a window of their own above everything else, sheets and the recovery screen included (ADR 0035).
Penpot: "Settings - Free" › "App Lock", "App Lock — App Switcher".

| State | When | Shows |
|---|---|---|
| Lock screen | App lock on: every cold launch, and a return from the background after the Require delay | App icon, "Keep is locked", "Unlock to see your expenses.", bottom button "Unlock with Face ID" (Touch ID / Optic ID / "Unlock" for passcode only). Face ID starts by itself once per visit; after a cancel the button asks again |
| Privacy cover | App lock on and the app inactive or in the background (app switcher, Control Center) | The app icon on the plain background (light grey / black); no text |

Siri's add-draft intents keep working while locked. On Android the same two views are in a dialog window of the activity,
and the button is always "Unlock" (ADR 0090).

---

## First-launch intro — `IntroGuideScreen` (IntroGuide package)

Full-screen overlay above the tab bar in `AppRootView`, shown while any intro step is unanswered
(`IntroGuideStatusProviding.isPending`); the recovery screen comes first when both are needed. It shows the
first pending step; more guidance steps will join it later. On Android it takes the tabs' place instead (ADR 0093). Steps:

### Usage statistics — `AnalyticsConsentScreen`

KEEP-114, ADR 0050. Hero (chart symbol), "Help improve Keep", a short
explanation, a card listing what's shared (screens and features used, crash reports) and what never is
(amounts, descriptions, names), and a footnote pointing to Settings › About. Two buttons of the same
style and size at the bottom: **Share** and **Not now**; nothing is preselected. Either answer closes it
for good; About › Support › Share usage statistics changes it later. Mockups: Penpot page
"Analytics Consent".

## Blocking recovery — `DocumentRecoveryScreen`

Full-screen overlay above the tab bar in `AppRootView`, with no way to dismiss it; everything presented closes first and unsaved input is discarded. It closes by itself once a valid file is open. The file pickers present over it and return to it when left without finishing. Mockups: Penpot page "Space Recovery".

| Situation | Primary | Other options |
|-----------|---------|---------------|
| The file can't be opened | Try Again | Save to New iCloud File, Open Another File, Use Local Storage |
| After Save to New iCloud File | Share File | Done (text button) |

A failed Try Again or action says so in a line above the primary button. Failures are retried silently on foreground.

**Android** shows the same screen with **Save to New File**. After saving, **Done** is the only action: the new file is
shared in the app that stores it.

The "Opening your data…" overlay (`DocumentOpeningOverlay` in SharedAccess, with Cancel) shows only for a file the user
chose to open, on both platforms.

---

## Home tab — `HomeScreen` (KEEP-094, ADR 0048)

Penpot page "Home": "Home / {Light|Dark}", "— No Plan", "— Over Plan", "— Empty". Tab icon `house`
(`house.fill` when selected).

**Nav bar:** gear (leading); title "Home". No trailing items.

**Body:** three sections in a fixed order. Each is a feature's view with its own view model; Favorites
shows first and takes taps while the others load. This month and Balance draw nothing (header included)
until their first load finishes, and stay hidden if it fails.

| Section | Content | Tap | Navigation |
|---------|---------|-----|------------|
| Favorites (header + "All favorites" while there is a favorite) | Up to 9 tiles (3 columns) in the user's order; a New Favorite tile in the next cell under 9; without favorites only an "Add your first favorite" row | Tile: quick-add with prefill; New Favorite / add row: Add Favorite; "All favorites" | Sheet → Add Transaction; Sheet → Add Favorite; Push → `FavoritesScreen` |
| This month (header with the month name) | With a plan: "$760" / "left of $3,100" · "$63" / "a day", bar with pace marker; over the plan: "$160" / "over plan of $3,100" (negative) · "$3,260" / "spent", negative bar. Without a plan: "$2,340" / "spent" · "$3,900" / "received" (income) and "Plan your month ›" | Card; "Plan your month" | Switch to the Budget tab; Sheet → plan editor |
| Balance | Net worth / "net worth" on the left, Assets and Liabilities (negative color below zero) on the right, in the default currency | Card | Push → `AccountsScreen` (add/edit account: account form sheet; account row: its edit form) |

---

## Favorites — `FavoritesScreen` (pushed from Home › All favorites)

**Nav bar:** back (Home) top-left; title "Favorites"; trailing **"…" menu**: "View as" Grid / List
(remembered) and Edit (disabled without favorites). In edit mode the menu becomes a **✓ Done** button.

**Body:** a 3-column grid of tiles or a list card.
No floating button: **New Favorite** is the last tile (grid) or last row (list), and with no
favorites it is the only item. Favorites without a fixed amount show "Any amount".
Mockups: Penpot page "Favorites" ("Favorites / {Light|Dark}", "— List", "— Menu"; back button, Home selected).

| Element | Tap / action | Navigation |
|---------|--------------|------------|
| "…" → Grid / List | Change layout | In-place |
| "…" → Edit, ✓ Done | Enter / leave edit mode | In-place |
| Favorite tile or row (normal) | Quick-add transaction with prefill | Sheet → Add Transaction |
| Favorite tile or row (edit mode) | Edit favorite | Sheet → Edit Favorite |
| New Favorite tile or row | Add favorite | Sheet → Add Favorite |
| Tile delete badge (edit mode) | Remove favorite | In-place |
| Tile drag (edit mode) | Reorder favorites | In-place |
| Tile VoiceOver actions "Move earlier / later" (edit mode) | Reorder favorites | In-place |
| Row swipe / edit-mode delete (list) | Remove favorite | In-place |
| Row drag handle (list, edit mode) | Reorder favorites | In-place |

---

## Transactions tab — `TransactionsScreen`

Icon `list.bullet`, the same when selected (KEEP-168).

**Nav bar:** title "Transactions" (set in `MainTabView`).

**Header:** `PeriodSwitcherControl` — chevrons change period; the title's menu picks Day / Week / Month /
Year, then (after a divider) Custom and All time, with a checkmark on the current one (Penpot
"Transactions / {Light|Dark} — Period Menu"). Custom opens a popover under the title with From / To
rows and OK / Cancel ("— Custom Period"); a row's date opens a calendar under it, inside the popover. A tap
outside the popover closes an open calendar first, then the popover (no change); Custom and All time have no chevrons and show a small
down-chevron after the title ("— All Time"). Week, Custom and All time titles are a range of days in the
Date format setting ("01.01.2022 – 06.11.2026"); All time runs from the first transaction to the later of
today and the last one. The capsule hugs its title; a long title shrinks to fit. Weeks follow Settings ›
First day of week. Custom and All time are not remembered across launches.

**Total row:** net amount for selected period (hidden when day view).

**Body:** grouped `List` by day (Drafts section first) or empty state. A split is one row (split icon,
total, the parts' shared description and tags), merged from its parts (ADR 0067). Opened with a category
filter (Overview drill-down), the list shows the matching parts as rows of their own instead; a search
shows a split's row only when every part matched, else the matching parts.

**Drafts section:** Siri drafts, Apple Pay drafts and drafts of recurring rules together, by date (Penpot "Transactions /
{Light|Dark} — Drafts"). They don't count in totals. The category icon stays; a glyph starts the
subtitle to show where the draft came from: ↻ + "Weekly · Food & Drink" for a recurring draft, a mic +
the spoken text for a Siri draft, a mic + "Interpreting…" while Siri's text waits for interpretation (the
title is then the spoken text in quotes, the amount column is empty, and with no category yet a grey mic
fills the icon circle), stacked layers for an Apple Pay draft (one with a Wallet card or merchant; also in the
icon circle without a category). A draft without an account (a Siri draft not yet interpreted) is listed too, with
no amount. A draft without an amount (a rule with Any amount) shows "Any amount" in secondary text;
confirming a draft that lacks an amount or an account opens Edit draft instead. A draft of a rule with
Any account has neither (Any account means Any amount).

**Add:** the tab bar **+** (`AddTabHitArea`): tap → Add Transaction sheet; hold (~0.2s) → **voice input** sheet. There is no quick-action menu; splits start from the Add Transaction sheet. The **Hold + to speak** tip points at + (see Feature tips).

| Element | Tap / swipe | Navigation |
|---------|-------------|------------|
| Transaction row tap | Edit transaction | Sheet → Add Transaction (edit) |
| Split row (or split part) tap | Edit split | Sheet → Add Transaction in split mode |
| Draft row tap | Edit draft | Sheet → Add Transaction (edit draft) |
| Swipe leading (draft) | Confirm draft; a full swipe confirms too | Edit draft if validation fails |
| Swipe leading (not drafts) | Add to favorites | Sheet → Add Favorite (from transaction) |
| Swipe trailing | Delete (a split row: every part); on a draft a full swipe deletes too. On a recurring draft it reads **Skip**: the day isn't generated again (on every device for a shared rule) | In-place |
| Swipe trailing (not drafts) | Copy | Sheet → Add Transaction (copy) |

**Notification taps** (a Siri draft notification or a recurring reminder, "Rent is due today": the
rule's name, else its category, else Expense/Income; never the amount)
open the app on this tab with the draft's form (Edit draft) on top; for an automatic rule, or an
occurrence already confirmed on another device, the transaction's Edit form; for one skipped or deleted
meanwhile, the "Couldn't open this transaction" toast. The form replaces any open sheet. On a cold launch
the tap is held until the tab view is on screen. While the space can't be opened (the recovery screen),
a tap opens nothing and shows no toast.

---

## Budget tab — `BudgetScreen` (KEEP-076)

Took the Accounts tab's slot. Icon `calendar.badge.checkmark`, the same when selected (KEEP-168). Mockups: Penpot page
"Budgets" ("Budget / {Light|Dark}", "— Past Month, Saved More | Saved Less | Overspent", "— No Plan", an RU
board; "Edit Budget / …", "Edit Budget / {Light|Dark} — Amount", "Add Categories / …").

**Nav bar:** gear top-left; title "Budget"; trailing **pencil** (only with a plan) → plan editor sheet.
**Month switcher** (months only) under the title.

**Body:** four sections in a fixed order (whole currency units, the default currency). Spending, Income and
Savings share one card layout (`BudgetSummaryCard`): the actual value with its caption under it on the
left, the reference (plan, expected income, or the previous month) with its caption on the right, a bar,
and a footer (difference left, detail right). Values come first, so long captions never move them.

| Section | With a plan, current month | Past month | Without a plan |
|---------|---------------------------|------------|----------------|
| Spending | "$2,340 spent" · "$3,100 plan", bar with pace marker, "$760 left" · "12 days left · $63 a day" | "$3,260 spent" · "$3,100 plan", bar, "$160 over plan" / "$200 below plan" | "spent so far" · previous month's figure with its month name |
| Income (compact) | "$3,900 received" · "$4,200 expected", thin bar with pace marker | same, full bar | "received so far" · previous month |
| Savings | "$1,560 saved so far" · "$1,100 plan", neutral colors, bar (notch at the plan once past it) | green at or above the plan (full bar, notch), orange below it, "−$410" red when negative (zero dot, red to its left); footer "$200 above plan" / "$160 below plan" | "saved so far" · previous month |
| By category / Plan card | Rows by usage: icon, name, "$80" with "left"/"over" under it, bar (accent / warning / negative) with pace marker, "$520 of $600" | Final rows, no pace, normal or over | "Plan your month" card with **Create Plan** |

**Create Plan:** opens the plan editor sheet.

### Plan editor (sheet) — `BudgetPlanEditorScreen`

✕ (leading), ✓ save (trailing; disabled until the expected income is set). Expected monthly income
(`AmountValueView`, default currency), a summary bar (Categories / Everything else / Savings, or
"Over-planned" in red), Planned Spending rows (category lines, Everything else, **Add category** → push
**Add Categories** multi-select picker), footer, **Delete Plan** (confirmation). A red minus on each
category row removes that line and updates the totals at once; Everything else and Add category have no
minus and align with the category content. Tapping an amount opens a short keypad sheet over the editor
(as on Split) with only Done; a long press on a category row also offers Remove.

---

## Accounts — `AccountsScreen` (Home › Balance, and Settings › Manage › Accounts)

Pushed from Home's Balance card (KEEP-094) and inside the Settings sheet. From Home, the account form opens
as a sheet; inside the Settings sheet it is pushed. Penpot "Accounts / {Light|Dark}" shows it pushed from
Home. The same screen in selection mode is the account picker inside the transaction/favorite/recurring-rule
form sheets.

**Nav bar:** back (Home or Settings) top-left; title "Accounts"; trailing **…** (Group-by menu, shown when the
list is non-empty). No floating button.

**Body:** card-styled list (loading/error states):
1. **Net worth** card: total in the default currency, with Assets and Liabilities underneath.
2. One section per group, following the **Group by** choice — **Category** (default): Cash & Bank, Savings &
   Investments, Credit, Other; **Type**: one section per account type, in type-picker order; **Currency**: one
   section per currency code, alphabetical. Empty groups are hidden, each section header shows the group's
   name (category title, type name or currency code) and its subtotal converted to the default currency like
   the net worth card. Rows: icon, name, "Type · Currency", balance (negative color only below zero). The
   default account has an accent star (`star.fill`) right after its name (the name truncates before it;
   VoiceOver reads "Default account") and is the first row of its section; the others keep store order.
3. **Add Account** card at the end. With no accounts it is the only item (empty state).

| Element | Tap / swipe | Navigation |
|---------|-------------|------------|
| Account row | Edit account | Sheet → Edit Account form (from Home); Push (in Settings) |
| "…" (Group by) | Choose Category / Type / Currency | In-place (the sections re-group); the choice persists across launches |
| Swipe leading | Set as default (star; hidden on the default) | In-place: the star moves and the row moves to the top of its section, animated |
| Swipe trailing | Delete account | Confirmation alert → in-place |
| Add Account card | Add account | Sheet → Add Account form (from Home); Push (in Settings) |

### Account picker (selection mode, pushed inside a form sheet)

The same screen in selection mode: a row tap selects the account (and pops); the grouped sections follow the
persisted Group-by choice like the management list, with the same default-account star and order, and the Add
Account row stays (its form pushes on the same stack). It shows no net worth card and no Group-by menu.

---

## Overview tab — `OverviewScreen`

**Nav bar:** title "Overview" (or subcategory name when drilled in). Root only: trailing chart mode
button (line-chart icon in donut view, pie icon in line view); the choice is stored under
`overview.chartMode` and survives relaunches.

**Header:** `PeriodSwitcherControl` (previous / next, title menu Week / Month / Year, then Custom and All
time, as on Transactions; starts on the current month). Donut view at the root adds the Expenses / Income switch (`CapsuleSegmentedControl`).

**Support card** (root only, once; KEEP-105, Penpot "Overview / Light — Support Card"): under the period
switcher, a card with a heart, "Enjoying Keep?", one line of copy, a tonal **Support Keep** button and
an ×. It shows the first time Overview appears after 30 transactions were added on this device and 14
days have passed since the count started (`SupportPromptPolicy`), never after a donation and never in a
launch that asked for the system review prompt. Once shown it's recorded at once: it stays for that
session and never comes back. × or a donation hides it. A build with tips off never shows it, but its count
still starts, so it can show once a later version turns tips on. Monetization's `SupportCard`, placed by AppUI
through `OverviewViewsFactoryImplDeps.makeTopCard()`.

**Body, donut view** (root and drill-down): pastel donut with the period total in the center under the
caption "Total" (expenses and income alike; at most 8 slices, the rest grouped into Other). The donut fills
its card less 36 pt on each side (KEEP-169, Penpot "Overview / Light — Bigger donut"); a total too wide for
the hole switches to the locale's compact notation ("$55.6K", "55,6 тыс. ₽"). Then **By category** rows (`CategoryShareRow`: icon, name,
amount, share bar, percentage), or the empty state. Rows past the 7th own slice use the Other color.
On a drill-down, money assigned to the parent itself gets a **No subcategory** row and slice (so the
total equals the parent's row one level up), and a **Show all transactions** card follows the list.

**Slice selection** (KEEP-172): tapping a slice selects it, tapping it again clears the selection, and
tapping another moves it. While a slice is selected the other slices shrink to 1/1.2 of the outer radius
(the hole stays), so the selected one reads about 20% larger; the center shows the slice's name ("Other",
"No subcategory"), amount and share; its row moves to the top of **By category**, drawn bigger (for Other,
every grouped row, in list order). Changes animate unless Reduce Motion is on. Each slice is a VoiceOver
button (name, amount and share; selected trait). Every reload (period, type, chart mode, returning to the
screen) clears the selection. Rows still navigate on tap; only the donut selects.

**Body, line view** (root only): line chart of Income, Expense, Cash flow and Balance, then the
**Trends** rows ("vs <previous period>"). Week and Month have a point per day (running totals), Year a
point per month. Custom and All time pick by length: days up to 31 days (running totals), months up to 24
months, years beyond (per-bucket values). Custom compares with the preceding range of equal length; All
time has no comparison (no "vs …", no change percentages; Penpot "Overview / {Light|Dark} — Line Chart,
All Time"). Drill-downs keep the selected period, Custom and All time included.

| Element | Tap | Navigation |
|---------|-----|------------|
| Chart mode button | Switch donut ↔ line chart | In-place |
| Support card › Support Keep | Leave a tip | Donation sheet (over Overview) |
| Support card › × | Hide the card for good | In-place |
| Period title | Menu: Week / Month / Year / Custom / All time | In-place (Custom: popover) |
| Expenses / Income switch | Switch category type | In-place |
| Donut slice | Select / deselect the category | In-place (center, row order) |
| Category row | Drill down | If its subcategories have spending in the period → push nested Overview; else → push Transactions list of that category + period |
| No subcategory row (drill-down) | Parent's own transactions | Push Transactions list of the parent category only ("Food · No subcategory") |
| Show all transactions (drill-down) | Whole category | Push Transactions list of the parent and all its subcategories |
| Transaction row in a pushed list | Edit | Transaction form sheet (same as the Transactions tab) |
| Trends row | Show / hide that line (the chart rescales) | In-place |

---

## Categories — `CategoriesScreen` (pushed from Settings › Manage)

**Nav bar:** back; title "Categories"; trailing glass capsule **Add** (+) and **Reorder** (↑↓). In
reorder mode the capsule becomes one ✓ button that ends the mode.

**Body:** Expense / Income switch; a search field above the list (pull down to reveal, hidden in
reorder mode) that filters categories and subcategories; one card per category with subcategories,
consecutive categories without subcategories share a card. A category with subcategories can be
collapsed (remembered across launches); collapsed, it shows "N subcategories". Order: the
device's saved order, which starts as the default order (most often logged first, KEEP-118) and changes
with Reorder; categories without a saved position come last, by name.

| Element | Action | Navigation |
|---------|--------|------------|
| Category row | Tap: edit | Push → Edit Category |
| Category row | Swipe left → Delete | Delete Category sheet |
| Collapse chevron | Fold / unfold subcategories | In-place |
| Reorder | Reorder mode: grips on every row; categories move within the list, subcategories within their parent; rows aren't tappable | In-place |
| Add (+) / empty-state CTA | Add category of the selected type | Push → Add Category |
| Undo (toast after a deletion, 6 s) | Restores the categories and their transaction links | In-place |

**Picker mode** (choosing a category for a transaction or favorite, or where a deleted category's transactions go): the same list
with search; tap selects. No Add, Reorder or Delete.

### Delete Category sheet (`CategoryDeletionSheet`)

A medium/large sheet over the Settings sheet, shared by swipe and the Edit form: "Delete “Name”?",
how many subcategories go with it and how many transactions use it, then a choice: **Move
transactions to** a category or **Leave uncategorized**. For a subcategory the parent is preselected.
Move transactions to pushes "Choose Category" inside the sheet (which grows to the large detent): the
grouped Categories list of the same type in picker mode (search, collapse, the user's order; no Add,
Reorder or Delete), without the category being deleted and its subcategories. A tap selects and pops. **Delete Category** confirms, closes the sheet (and the Edit
form) and shows the Undo toast on the list.

### Add / Edit Category (pushed)

Top card: icon preview (tap → icon picker) and name. Add: Type switch (prefilled from the list) and
Parent category. Edit: read-only Type ("A category's type can't be changed"), Parent category, then
**Delete Category**. ✓ in the toolbar saves (enabled when the name isn't empty).

| Row tap | Navigation |
|---------|------------|
| Icon preview | Sheet → Choose Icon (see below) |
| Parent category | Push → Parent Category picker: search, "None", then the type's top-level categories with a check on the current one. Disabled for a category that has subcategories |
| Delete Category (Edit) | Delete Category sheet |

**Choose Icon (sheet, also from Add / Edit Account):** ✕ and ✓ at the top, then a preview card with the
selected icon and the name, the search field and section chips. The grid scrolls below them: Suggested
(from the name; while it's empty, from the parent category or the account type; hidden when nothing
matches), Recently used, then the catalogue sections (Finance and Brands last for categories, first for
accounts); while searching, one ranked grid with a result
count or "No icons for "x"". Tap selects and updates the preview; ✓ applies (enabled once the selection
differs), ✕ discards. Opens with the current icon selected, scrolled to it if it isn't in the top sections.

---

## Recurring — `RecurringRulesScreen` (pushed from Settings › Manage)

Recurring package, built by `RecurringViewsFactory`.

Penpot page "Recurring Transactions" (list, empty state, delete alert, New / Edit Recurring, Make
Draft alert, Repeat sheet boards).

**Nav bar:** back; title "Recurring"; trailing glass **+** → New Recurring.

**Body:** active rules by next date, then an **Ended** section (dimmed), then the footnote "Swipe left to
delete." Row: category icon, name (else the category's name, else the type), subtitle "Weekly · Next 18 Nov ·
Automatic" (an automatic rule is the shared one, so there's no separate shared marker) or
"Monthly · Ended 31 Oct" (wraps to a second line rather than truncating), and the amount or "Any
amount". Empty state: "No recurring transactions" with
how to add one. A rule this version can't schedule (an unknown frequency or type from a newer app, an
interval above 999, a day that isn't valid) is listed without a next date and can't be opened, only
deleted.

| Element | Action | Navigation |
|---------|--------|------------|
| Row tap | Edit the rule | Push → Edit Recurring |
| Swipe left → Delete | Alert "Delete “Rent”? Transactions it already added stay. Its drafts waiting for review are removed." | In-place |
| + | New rule (no transaction is added) | Push → New Recurring |

**Toasts:** "Couldn't delete the recurring transaction" when a delete fails (the rule stays listed);
"Couldn't open this recurring transaction" when Edit Recurring closes because its rule is gone (deleted
on another device), from a newer app, or couldn't be read.

### New / Edit Recurring — `RecurringRuleFormView` (pushed)

A plain table form, pushed inside the Settings sheet (not a sheet; back is hidden), with ✕ and ✓ in
the toolbar. Top to bottom: **Expense | Income** segmented control; a card with Name (placeholder: the
category's name, else "Optional"), Amount (no chevron; opens the amount sheet; empty = Any amount, draft
rules only), Account (› to the picker; for a draft rule with an account ⓧ replaces the chevron and
clears it to "Any account" in secondary text, clearing the amount too), Category ›, Tags ›. Without an
account the Amount row is disabled ("Any amount" dimmed) and the card's footnote reads "Choose an account
to enter an amount." Then the Create as card as on the Repeat sheet, the schedule card (Starts, Repeat,
Every, End repeat, summary footnote; Repeat has no Never here) and the Remind me card, without the Keep
switches (the form edits the values directly); Edit adds **Delete Recurring** (the delete alert above).
✓ needs a category; for Transaction also an account and an amount (switching a rule with Any account to
Transaction keeps ✓ disabled until both are set).
Saving never adds a transaction. Edits change future occurrences only. Create as also moves the rule:
switching an existing Transaction rule to Draft asks on ✓: "Make “Rent” a draft? Other people with this
space will no longer see this rule. Its occurrences will wait for your review on this iPhone." →
**Make Draft** saves it on this iPhone only (Cancel keeps the form open). Draft → Transaction moves it
into the space without asking.

**Failures** (toasts; the form stays open): "Couldn't save the repeat" (the rule wasn't saved);
"Couldn't save the reminder" (the rule was saved, this device's reminder setting wasn't; the next ✓
updates the same rule and retries); "Couldn't delete the recurring transaction". A rule that can't be
opened closes the form, and the list shows its toast (above).

| Row | Navigation |
|-----|------------|
| Amount | Sheet → amount sheet |
| Account / Category | Push → account / category picker (same stack) |
| Tags | Sheet → tag picker |

---

## Tags — `TagsListScreen` (pushed from Settings › Manage)

Penpot page "Tags" (KEEP-090). Search field always visible; `+` (glass) opens the **New Tag** alert. An
inset-grouped list of every tag with its transaction count, or "Unused" for a tag only this device keeps.
While searching, an **Add “x”** row (the name as it
will be saved) comes first when no tag has exactly that name; with no matches its footnote says so.
Empty state: "No tags yet" with **Add Tag**.

| Element | Action |
|---------|--------|
| `+`, Add Tag, Return or Add “x” in search | New Tag alert (text field, Add) / creates the searched tag |
| Row tap, Rename (context menu) | **Rename Tag** alert, prefilled, "Used by N transactions." |
| Delete (swipe, context menu) | Used tag: **Delete tag sheet**. Unused tag: deleted at once, toast "“x” deleted" with **Undo** |

Tags are never merged: a New Tag or Rename Tag name that another tag already has brings the alert back
with the typed name and "“x” already exists. Enter a different name." A failed add, rename or delete shows
an alert; a failed Undo offers Undo again.

### Delete tag sheet (`ConfirmationSheet`, over the Settings sheet)

Negative hero, "Delete “x”?", "It will be removed from N transactions. The transactions stay.", **Delete
Tag**. Fits its content; ✕ or a swipe down keeps the tag. The deletion runs after the sheet has closed.

### Tag picker — `TagsPickerSheet` (sheet over the transaction, favorite and recurring rule forms)

✕ (keeps the form's tags), "Tags", ✓ (hands the selection back). Opens at the medium detent, drags to
large. Search field always visible. Sections **Selected**, **Recent** (up to 5 recently used tags) and
**All Tags**; a tag's section is fixed while the picker is open, so tapping only moves the checkmark.
While searching: one flat list with the Add “x” row on top when no tag matches exactly; adding selects the
new tag (it joins Selected) and ends the search, so ✕ and ✓ show again (an active search hides them).
Return picks an exact match or adds the name. No delete here; tags are managed in Settings › Tags.

---

## Currencies — `CurrenciesScreen` (pushed in the Settings sheet or the account form)

One list, two modes. Both: search field (name, English name, code, country, symbol; pinned matches
first), **Pinned** section on top, then **All Currencies**; a pinned currency appears only in Pinned.
Swipe right (or long-press) on a row: **Pin** / **Unpin**; the default currency can't be unpinned.

| Mode | Opened from | Title | Rows | Tap |
|------|-------------|-------|------|-----|
| Management | Settings › Manage › Currencies | "Currencies" | "Default Currency" section first; subtitle "1 EUR = 117.18 RSD" or "No rate"; chevron | Push → Currency Details |
| Picker | Settings › Default currency | "Default Currency" | In Pinned the subtitle is the code plus "Default" and "N accounts" when they apply (a manual pin shows only the code); "CODE · Country" elsewhere; checkmark on the default | Select, pop |
| Picker | Account form › Currency | "Currency" | Same; checkmark on the account's currency | Select, pop |

### Currency Details (pushed)

Header (symbol badge, name, "CODE · Country"). Edits are a draft: the ✓ button saves them and goes back, and it is active only for a valid change. Back discards them. The default currency has nothing to edit and no ✓.

| Section | Content |
|---------|---------|
| Exchange Rate (not for the default) | "1 EUR = 117.18 RSD", the inverse, **Custom Rate** toggle (on: decimal field; an invalid value shows an error). Footer: last update and "Rates by Exchange Rate API" link, or today's rate when custom |
| Default Currency (default only) | Explanation of what the default does |
| Pin to Top | Toggle (disabled and on for the default); footer: how many accounts use it |
| Accounts | Accounts in this currency with balances (not tappable) |
| Default Currency switch (not for the default) | On: the rate section hides and Pin to Top locks on. ✓ sets the default, pins it and refreshes rates in the background |

---

## Modal: Settings — `SettingsScreen`

**Nav bar:** title "Settings". Grouped `List`.

### General
| Row | Tap | Navigation / effect |
|-----|-----|---------------------|
| Theme | Push | Theme picker → saves, pops |
| Default currency | Push | Currency picker ("Default Currency") → saves, pops |

### Language
| Row | Tap | Navigation / effect |
|-----|-----|---------------------|
| App language | Push | UI language picker → restart alert |
| Voice recognition language | Push | Voice language picker → saves, pops |

### Transactions
| Row | Tap | Navigation / effect |
|-----|-----|---------------------|
| Export transactions | Push export screen | Period, summary → share sheet → toast if shared |
| Import transactions | Push import flow | Start → file picker → Review → Importing → Result |
| Shared access | Push | Shared access screen |

### Shared access (pushed; `SharedAccess` module, Penpot page "Shared Access")

| State | Content | Actions |
|-------|---------|---------|
| Not set up | Hero, explanation, footnotes "Invited to a space? … look under Shared or Recents" and "Requires iCloud Drive" | **Share Space…** → Share Space sheet; **Join a Shared Space…** → system file picker with no starting folder, so it opens where the person last was (a shared space lives in the owner's iCloud Drive and shows under the picker's Shared tab or Recents; iOS has no API to open that tab) → incoming-file sheet (below) |
| Active | Status card (space name, sync line: Synced / Syncing… / Offline), Space card (Owner · You, or Shared by · name and Your access; whether iCloud reports the file as shared isn't shown in 1.0: it went stale after Invite People, KEEP-091; KEEP-188 brings it back), Invite People, Show in Files, hint about Collaborate | Invite People → system share sheet; Show in Files → Files app; **Leave Shared Space** (owner and participant; the owner's footer says the people invited keep editing and points to Files to remove them) → confirmation sheet |

Sheets over the Settings sheet (short decisions about the screen underneath, like Delete Category):

| Sheet | Content | Actions |
|-------|---------|---------|
| Share Space | File name (prefilled "Budget", the same in every language; also the placeholder and the name used when left empty; clear button), hint "choose Collaborate, keep Can make changes" | **Share** → file in the app's iCloud Drive folder (a name already there asks "Replace “Name”?" first: replacing overwrites that file, also for everyone it's shared with; Cancel keeps the sheet) → system share sheet once the sheet closes; **Choose Another Location…** → system export picker |
| Leave Shared Space | What happens: this iPhone switches to its own copy; the file stays in iCloud. Owner: the people invited keep editing it; to remove their access, stop sharing in Files | Confirm (red); owner also **Show in Files**; ✕ |

**Android** (`SharedSpaceStorage.pickedFile`): the space is a file the user picks in another app's storage, such as
Google Drive. Share Space has one action, **Choose Location…**, which opens the system's "save to" picker, and no share
sheet follows: people are invited in the app that stores the file. The active screen has the status card, a hint about
inviting, and Leave Shared Space ("Not saved to the file yet. Trying again." on the card while a write to the file has
failed), without the owner, access, Invite People and Show in Files rows. A picked file gets the
Join, Switch, View only, Downloading, Couldn't Open or Update sheet, with texts that don't mention iCloud; one that can't
be read shows an alert with the reason. The way in is Settings › Shared access.

### Incoming-file sheet (`SheetDestination.incomingFile`, from `onOpenURL` or Join a Shared Space…)

`IncomingFileCoordinator` classifies the file first (ADR 0038), then `MainTabView` shows one sheet in place
of Settings; it waits while a form with input is open. The same file already in use shows a toast
"… is up to date" instead. While the recovery screen is up, the file goes through its "Replace Local Data?" prompt.

| Case | Title | Actions |
|------|-------|---------|
| Shared file, participant | Join "…"? (owner, access, what's replaced) | **Join** / ✕ |
| Shared file, owner on another device | Use "…" on This iPhone? (last change) | **Use on This iPhone** / ✕ |
| Own unshared iCloud file | Use "…"? | **Use This File** → then Invite People offer (**Invite People** → share sheet / Not Now) |
| Another shared file while sharing | Switch to "…"? | **Switch** / ✕ |
| Plain copy | Open a Copy of "…"? (and "Leaves …" when sharing) | **Replace with Copy** (red) / ✕ |
| View only share | "…" Is View Only | **Open a Copy** (red) / ✕ |
| Not downloaded yet / unreadable / newer format | Downloading… / Couldn't Open / Update Keep to Open This Space | Cancel / OK / Open App Store, Not Now |

### Export transactions (pushed)

Period: All time (default), This year, Custom (From and To; a range can't be inverted). Summary: count, covered dates, file name, updated live. Pinned **Export N transactions** → system share sheet; a toast confirms only a completed share. With no transactions the button is disabled and the screen says why.

### Import transactions (pushed)

| Screen | Content | Navigation |
|--------|---------|------------|
| Start | What the file needs, Get a template (share sheet), pinned Choose CSV file. An unusable file shows an inline card and Choose another file | System file picker → push Review. Nothing is written |
| Review | File, new accounts and categories (toggle, consequence when off), duplicates (Skip / Import anyway for all), problems, pinned Import N transactions | Push Import Duplicates, push Import Issues, Import → Importing |
| Import Duplicates | One scrolling list of pairs: file row above the existing transaction, differences highlighted, Skip / Import per pair | Back to Review |
| Import Issues | Row number and reason. Pinned Save rows to fix shares a CSV of only those rows, with `row` and `issue` columns | Back |
| Importing | Replaces Review: one bar, N of M, Cancel. Back and sheet swipe are off | Cancel removes everything written → Review |
| Result | Replaces Importing: added, skipped and problem counts | Issues row → Import Issues; Done → Settings |

A split (rows with one `groupId`) is all-or-nothing: for failures, skips and duplicate choices. Duplicates match on calendar day (never time of day), type, amount and accounts.

---

## Transaction form (root sheet) — `AddTransactionSheet`

Add / Edit / Copy / Edit draft / Edit split all open this sheet (`SheetDestination.transaction`).
Penpot: pages "Add Transaction" (with the "— Repeat On" boards), "Split Transaction" and "Recurring
Transactions" (Repeat sheet).

**Header:** close (✕) top-left; top-right a grouped glass control `[ Today | ↻ ]`: the date → date picker
sheet, **↻** → Repeat sheet. With Repeat on, ↻ is accent-tinted and names the frequency ("↻ Monthly").
↻ shows on Add, Edit and Copy of an Expense or Income; it is hidden for Transfer, in split mode and on
Edit draft (confirming a draft must not create another rule). Repeat set before switching to Transfer
comes back on switching back; saving a Transfer never creates a rule. Edit and Copy always open with ↻
off: nothing is read back from a rule.

**Body:** type (Expense / Income / Transfer, capsule control), amount card with the account button,
split button + category button, tags row (tag chip → tag picker, then selected and suggested tags),
note, keypad, bottom row: star (favorite picker) + **Save <Type>**. No draft toggle: manual entry
always saves a real transaction.

**Small screens:** the body stays in view where it fits. On a screen too short for it (iPhone SE 2nd
generation: Expense needs about 626 pt, Transfer about 693 pt, and the sheet gives about 547 pt) the whole
body, Save included, scrolls under the header, which never moves. SwiftUI measures this
(`ViewThatFits`, with 8 pt of overflow tolerated), so no screen size or device model is hard-coded.

**Transfer:** From and To cards; the focused card takes keypad input. Tap a card → focus moves there;
tap its account button → account picker (focus stays). Cross-currency: rate line on the To card.
To follows From (rate or 1:1) until typed into; the first digit typed into a derived To replaces it.

| Element | Navigation |
|---------|------------|
| Account button | Push → account picker |
| Category button | Push → category picker (can add/edit categories from there) |
| Tag chip | Sheet → tag picker |
| Star | Sheet → favorite picker: search (name, category, account), "Remove name" while one is chosen, Recent (with 6+ favorites) and All favorites, "Use “…”" for a new name, empty state. Picking a favorite fills the form (not the description); the star is filled while a favorite is picked or a name entered, and saving the transaction then updates that favorite or creates the named one (toast if that fails). A form opened from a favorite tap, Edit or Copy starts with the star off (ADR 0066). Mockups: page "Add Transaction", "Favorite Picker / …" |
| Split button (Expense/Income, new only) | In place → split mode. The **Split a receipt** tip points at it (see Feature tips) |
| ↻ | Sheet → Repeat |

### Repeat sheet (`RepeatSheet`)

From the Recurring package (`RecurringViewsFactory.buildRepeatSheet`), presented by the transaction form.
Full height, ✕ / ✓, title "Repeat", on a working copy (it opens on Monthly when Repeat is off).
- Create as card (its own card, at the top): Draft / Transaction (menu; value in secondary text, only the Repeat
  value is accented). It also decides who has the rule, in every storage mode. Footnote: Draft "Only on
  this iPhone. Each draft waits in Transactions until you confirm it."; Transaction "Added on its own on
  the due day, for everyone in this space."
- Schedule card: Repeat (menu: Never · Daily · Weekly · Monthly · Yearly), Every (N + stepper), End
  repeat (Never / On date, with a date row; On date starts a year after the start). Footnote: "Every
  month on the 16th. Next: 16 Dec." Never hides the Create as card and everything below Repeat.
- **KEEP FROM THIS TRANSACTION** (section header, then a card): Draft shows Account, Amount and Tags
  switches (all on by default; Amount is off and disabled while Account is off, and turning Account on
  again restores Amount's previous position), footnote "Turned-off fields stay empty in each draft."
  (plus "An amount needs an account for its currency." while Account is off). Transaction shows only
  Tags, footnote "Automatic transactions always keep the account and amount."; switching back to Draft
  shows the hidden switches as they were. Category, name and type always come from the transaction.
- Remind me card: Remind me on the due day, Reminder time (only while Remind me is on; default 9:00).
  In red under it, while notifications are off for Keep, a footnote says to turn them on in Settings ›
  Notifications. The first turn-on of Remind me asks for notifications.
  Turning Remind me on while notifications are already off shows the alert "Notifications are off" /
  "Turn on notifications for Keep in Settings to get reminders." with **Cancel** and **Open Settings**
  (the app's notification settings); the switch stays on and the red footnote stays. The same applies
  on New / Edit Recurring. On Android both texts name the phone's settings, and Open Settings opens Keep's notification
  settings there.

✕ or a swipe down keeps the previous settings; ✓ applies them, and Never + ✓ turns Repeat off. Saving the form saves the transaction (Add and Copy under the occurrence id of its
day) and the rule; if only the rule fails, the transaction stays and a toast says "Couldn't save the
repeat". If only this device's reminder setting fails, the sheet still closes (the transaction and rule
are saved; staying open would let a second Save add another rule) with the toast "Couldn't save the
reminder".

### Split mode (same sheet)

Title "Split Transaction", no type control (the type is locked once split is tapped), no keypad. Receipt total card (tap → Receipt Total),
"Split by category" rows with "$95.40 of $120.00", then **Assign remaining** or the **Over by …**
warning with **Set total**, then **Add category**; tags, note, **Save** (enabled when fully assigned).

| Element | Navigation |
|---------|------------|
| Total card | Sheet → Receipt Total (amount, keypad, Done) |
| Category row tap / swipe left | Sheet → Edit Category / delete |
| Assign remaining | Sheet → category picker (own stack) |
| Add category | Sheet → Add Category (amount, category, keypad, Add) |
| Category button in Add Category | Sheet → category picker (own stack) |

Entering split mode opens the first sheet from the B5 table; ✕ on that first sheet returns to the
plain sheet unchanged. The category button in Add Category has no clear (✕) button.

If the transaction (or any part of a saved split) can't be loaded for editing, the sheet closes and
a toast says "Couldn't open this transaction".

---

## Favorite forms (sheet)

New / Edit Favorite (also from a transaction's swipe action), laid out like Add Transaction: type,
**Name** (the tile title), amount card with the account (a new favorite starts on the default
account) and the keypad (empty = "Any amount", with **Clear amount** once set), category with ✕
(expense / income) or the destination account (transfer), tags (selected, then recent suggestions,
as on Add Transaction).
Bottom: **Save favorite** / **Save changes**; Edit adds a red trash button (confirmation, then delete).
Mockups: page "Favorites" ("Add Favorite / {Light|Dark}", "Edit Favorite / {Light|Dark}", "— Transfer").

| Element | Navigation |
|---------|------------|
| Category | Push → category picker |
| Account / to account | Push → account picker |
| Tag chip | Sheet → tags picker |

---

## Account form (pushed from Settings › Accounts and from account pickers)

**Nav bar:** ✕ (sheet) or back (pushed); title "Add Account" / "Edit Account"; accent ✓ saves.

**Body:** cards on the sheet background:
1. Name card: the account's icon with a pencil badge (opens the icon picker), name field, clear button.
2. Type, Currency, Starting balance. Footnote: the type sets the icon and the group on the Accounts screen.
3. "Include in net worth" and "Default account" toggles (Default is locked on for the first account and
   for the current default). Footnote about accounts outside net worth.
4. Edit only: **Delete Account** → confirmation alert → deletes the account and its transactions, closes
   the form.

The icon follows the type until the user picks one of their own.

| Selection row | Navigation |
|---------------|------------|
| Type | Push → Account Type picker: types in the Accounts screen's Category groups (Cash & Bank, Savings & Investments, Credit, Other) with icon and description; tap selects and pops |
| Currency | Push → currency picker ("Currency", checks the account's currency) |
| Icon | Sheet → Choose Icon (see Add / Edit Category) |

---

## Voice input (sheet)

`VoiceCaptureSheet`, a short sheet of one height opened by holding the tab bar **+** or by its "Voice Transaction" accessibility action. It records from the start. Top to bottom: status, live transcript, level, then two buttons that stay in place. Swiping down or tapping outside is the same as Cancel.

| State | Left | Right |
|-------|------|-------|
| Listening | Cancel | Done |
| Understanding (skipped under ~300ms) | Cancel | Done, disabled |
| Didn't catch that (nothing heard) | Cancel | Try again |
| Can't run (recognizer unavailable, microphone busy) | Cancel | Try again |
| Permission denied | Cancel | Open Settings |

Done closes the sheet and opens the **Add Transaction sheet** with what was recognised and the transcript in Note. Fields voice filled get an accent outline that fades. Recording stops by itself after 60s. The language is chosen in Settings.

Android shows the same sheet and states. Its level is one bar instead of the waveform, the transcript keeps its newest lines in view without scrolling back, and the permission text names only the microphone.

---
