# 0016. Date format setting: observable `AppDateFormatter` (not `@AppStorage`)

Status: Accepted

**Decision:** The date display format (`AppDateFormat`, 6 options, persisted as `UserDefaultsKey.appDateFormat`) is owned by a singleton `AppDateFormatter` in CoreUtilities (`Container.appDateFormatter`). It caches `DateFormatter`s, publishes `format`, and emits `formatDidChange` *after* a change. `DateSwitcherViewModel` (CoreUI) receives a `DatePeriodFormatter` of closures plus a change publisher, because CoreUI must not depend on CoreUtilities. CSV import/export keeps fixed `yyyy-MM-dd`.

**Options (2026-10-30):** System full (locale long style, "30 октября 2026 г."), System short (locale medium style, "30 окт. 2026 г."; raw value stays `system` so earlier choices carry over), `MMM d, yyyy`, `dd.MM.yyyy`, `MM/dd/yyyy`, `yyyy-MM-dd`. "Day Month Year" (`d MMM yyyy`) was dropped as a near-duplicate of System short; a stored `dayMonthText` falls back to System short.

**Why:** Unlike the theme (applied by one root view modifier, so `@AppStorage` is enough), date strings are built in view models (DateSwitcher, transaction section headers, add-transaction sheet), which can't observe `@AppStorage`, and live tabs must re-render when the format changes.

**Rejected alternatives:** `@AppStorage` per view (view models can't observe it); making CoreUI depend on CoreUtilities (breaks the "Core modules have minimal dependencies" rule); a router-pushed picker (the picker is a Settings-internal sheet, so no `SettingsActions`/context plumbing is needed).

## Update (2026-12-28, KEEP-136): streams, and CoreUI depends on CoreUtilities

- `AppDateFormatter` is `@Observable` (ADR 0074). `formatUpdates()` replaces `formatDidChange`, and `DatePeriodFormatter`
  is the closures alone: observation tracks what they read.
- CoreUI now depends on CoreUtilities, which this decision had rejected. `SettingsNavigationHandler` sends its requests
  through `EventBroadcast`, and a second broadcaster in CoreUI would repeat it. Core packages may depend on each other
  (ADR 0057), and CoreUtilities itself depends only on Factory.
- The date switcher still gets the format as closures, so it doesn't know where the setting lives.
