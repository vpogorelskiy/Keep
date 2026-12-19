---
id: KEEP-108
title: B03b Search filters
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
updated_date: '2026-11-29T16:25:00Z'
labels:
  - design
milestone: m-5
dependencies:
  - KEEP-004
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Builds on the conservative search in KEEP-004 (B03). Not scheduled yet; it lands after B3.

**Mockups:** Penpot "Keep", page "Search with Filters":
"Search with Filters / {Light|Dark} — Active" and "— Results". These boards are older than the B3
search boards. Where they differ from this plan (the "Search" title, the pinned summary that shows
the period, the "FILTER BY" label), this plan wins, and the boards are updated when this work starts.

### Goal

Answer "when did I pay X, and how much in total?" without scrolling month by month: search across
any date range and narrow results by account, category and amount.

### Behaviour changes

1. **Search modes**
   - When search opens with an empty query and only default filters, the screen shows the filter
     chips and a **Recent** card instead of the list.
   - When the query isn't empty, or any filter differs from its default, the screen shows results.
     Filters alone (empty query) are a valid search.
   - The period switcher is replaced by the **Period** chip while search is active, because search
     can cover more than one month.
2. **Results summary**
   - Pinned at the top: "N results · <period chip label>" and the filtered net total. When
     filtering, the total is the answer, so it doesn't scroll away.
3. **Filter chips:** one sideways-scrolling row of chips: Period, Account, Category, Amount.
   - **Combining:** filters combine with AND. Inside one chip, values combine with OR.
   - **Two states:**
     - Off: outlined, showing the name and a chevron ("Account ▾").
     - On: tinted, showing the value and an ✕ ("Cash ✕").
   - **Interaction:**
     - Tapping a chip's body always opens its picker, also when the chip is on, so the value can be
       changed without clearing it first. Only the ✕ clears.
     - Chips never reorder when turned on.
     - Opening a picker dismisses the keyboard, and closing it doesn't bring the keyboard back.

   | Chip | Picker | Options | Label when on |
   |---|---|---|---|
   | Period (on by default) | Native `Menu` | This month (the main list's period) · Last month · Last 3 months · This year · All dates · Custom range… (sheet with a graphical date picker) | "October 2026", "Last 3 months", "12 Sep – 3 Oct" |
   | Account | Native `Menu`, account icon and name, ✓ on the selected one | Any account, then the accounts. Only one can be chosen. A transfer matches if the account is on either side. | "Cash" |
   | Category | `.medium` sheet with its own search field, Expense and Income sections, multiple choice with ✓, **Done** | Categories, plus Uncategorized and Transfers | "Groceries", "Groceries +2" |
   | Amount | Small sheet: Min and Max fields (decimal keyboard), **Clear** and **Apply** | Either field may be empty. Compares absolute amounts in the transaction's own currency. | "$50–$200", "≥ $50", "≤ $20" |

   - **Period never disappears:** its ✕ sets it to **All dates**, shown in the off style.
4. **Resetting filters**
   - **✕ inside a chip** clears that filter. Its touch area is 44×44 pt, and its VoiceOver label
     reads "Remove <Filter> filter".
   - **Each picker has an "Any …" option** (Any account, Any amount, All dates).
   - **A "Clear all" chip** appears at the end of the row when two or more filters differ from their
     defaults.
   - **Ending search (✕) resets everything.** The next search starts with the main list's current
     period.
5. **Typing**
   - **Live results, with a light debounce:** results and the total update as the user types, with
     about 150–200 ms of debounce (`.task(id:)` and `Task.sleep`).
   - **Search key:** dismisses the keyboard, as in B3.
   - **Matching:**
     - Same fields as B3, minus account names, which the Account chip now covers.
     - Amount text stays searchable ("42.50").
     - Uses `localizedStandardContains`.
   - **Highlighting:** matched text in titles is shown in bold. The highlight uses the same matching
     function as the filter, so the two always agree.
6. **Recent searches**
   - **Shown** on the Recent card before typing, with a **Clear** button.
   - **Saved** when:
     - the user taps the search key,
     - the user taps a result,
     - search ends with a non-empty query that had results.
   - **Never saved** on individual keystrokes.
   - **Storage:** per device, capped at 10. A repeat of an existing query, ignoring case, moves it to
     the top.
   - **Tapping an entry** runs that query.
7. **Empty states**
   - "No results for “plumber” in October 2026", with **Search all dates** when Period isn't
     All dates.
   - **Clear filters** when other filters are on.
8. **Suggestions (search tokens)**
   - **When shown:** the query matches a category or account name.
   - **What it shows:** a single row above the field, for example "Category: Groceries".
   - **Tapping it** turns the typed text into that filter: the chip turns on and the field clears.
   - **No autocomplete list:** the live results already act as suggestions, and a list above the
     bottom field would cover them.
   - **Lowest priority:** this can ship after the chips if the PR grows.

### Non-UI work

- **Queries beyond one period:** `TransactionsViewModel` loads only the selected period. "All
  dates", "Last 3 months" and custom ranges need a date-range query through the transactions use
  case.
- **Separate search state:** a search view model owns its query and filters. It doesn't reuse the
  main list's `selectedPeriod`, so search doesn't move the main list.
- **Recent search storage:** per device, not synced (UserDefaults is enough).

### Out of scope

- Multiple accounts in the Account chip (would need a sheet like Category).
- Comparing amounts after currency conversion.
- Saved searches or smart lists.

### Open questions

- Should the Transfers option live in the Category picker or in a separate Type chip?
- Should the Recent card filter by what's typed, or hide as soon as typing starts?
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each chip opens its picker. The chosen value shows in the chip with its own ✕. Clearing works through the ✕, through "Any …", and through "Clear all".
- [ ] #2 Period options beyond the current month return matching transactions from those dates.
- [ ] #3 The pinned summary shows the count, the period label and the filtered total.
- [ ] #4 Recent searches follow the save rules above, are capped at 10, and **Clear** empties them.
- [ ] #5 UI tests: the Transactions suite covers each chip, Clear all, recent searches, and the empty state's "Search all dates".
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
