# 0048. Home tab: composed in AppUI from feature-owned sections (2026-11-29, KEEP-094)

Status: Accepted

**Decision:** The first tab is **Home** (Home · Transactions · + · Budget · Overview), replacing the
Favorites tab. It shows three sections in a fixed order: Favorites, This month, Balance (Penpot page
"Home").

- **Sections belong to their features.** Each feature builds its section through its own views factory
  and keeps its own view model: `FavoritesViewsFactory.buildHomeFavoritesView()`,
  `BudgetsViewsFactory.buildHomeMonthCardView()`, `AccountsViewsFactory.buildHomeBalanceCardView()`.
  `HomeScreen` in AppUI only stacks them in a `ScrollView`; it has no view model and reads no data.
- **Independent loading.** Each section loads on its own, so the favorites show and take taps before the
  cards below finish. This month and Balance draw nothing (header included) until their first load
  finishes: no placeholders and no zeros, which would read as real figures. A section whose first load
  fails stays hidden; the error is logged and tracked.
- **One action handler per section.** `.actionHandler`s don't chain (the nearest one wins), so each
  section gets its own: `favoritesRouter`, an AppUI handler for `BudgetsActions`, `accountsActionHandler`.
  Screens they push (the Favorites screen from "All favorites", Accounts from Balance) get the handler
  attached explicitly. Their destinations are registered once on the stack root (`favoritesPushRouter`,
  `accountsRouter`), not on the sections inside the scroll view.
- **Reload only on real changes.** The This month card reloads when transactions, categories,
  currencies or accounts change, through the same `observeMonthDataChanges()` as the Budget tab. It drops equal
  re-emissions: reading the categories republishes them, and without that each load started the next
  every 300 ms, re-rendering every categories observer (a "…" menu on the pushed Favorites screen froze).
- **No second Budget screen.** Tapping This month switches to the Budget tab (`BudgetsActions.openBudget`);
  "Plan your month" opens the plan editor sheet. Balance pushes the existing Accounts screen onto Home's
  stack, where adding and editing accounts open the account form sheet as the Accounts tab did before
  KEEP-076. Settings › Manage › Accounts stays as a second way in.
- **Favorites on Home:** up to 9 tiles (3 × 3) in the user's order, a New Favorite tile in the next cell
  while there are fewer than 9, "All favorites" whenever there is one (the Favorites screen is also where
  favorites are edited and reordered), and an "Add your first favorite" row without favorites. Home tiles
  only add transactions; they have no edit mode.

**Why:** a first screen that keeps entry fast (favorites) and shows where the household stands (the month
and the net worth) without moving Accounts back into the tab bar, which KEEP-076 gave to Budget. Keeping
the sections in their features reuses their formatting, progress bar and `AccountsSummary` (all internal
to the feature) and keeps the module rule: features import only `*Api` packages, and only AppUI sees all
three.

**Rejected alternatives:**

- **A `Home` / `HomeApi` feature module** with one view model that pulls favorites, the month summary and
  the accounts through Deps: it would duplicate Budgets' and Accounts' formatting, the budget bar and
  `AccountsSummary`, or force them public, and one shared view model would make the slowest source delay
  the others.
- **Growing the Favorites screen** into Home: Favorites would depend on Budgets and Accounts.
- **Loading placeholders** for This month and Balance (first mockups): dropped by the user; hiding the
  sections until loaded is simpler and the data is local, so it usually arrives within a frame or two.
- **Moving Accounts out of Settings › Manage again:** kept there, since Manage lists everything the user
  edits (categories, currencies, tags, recurring rules).

**Consequences:** the analytics screen `home` is new; Home's actions (`showAllFavorites`,
`openBudget`, `showAccounts`) are navigation and send no events of their own. The tab bar identifier is
`tabBar.home` (was `tabBar.favorites`), and Home's tiles have their own identifiers
(`home.favorite.<name>`), since the Favorites screen can be pushed on top of them. Tapping a favorite whose
record can't be read now shows the "couldn't open" toast instead of doing nothing.
