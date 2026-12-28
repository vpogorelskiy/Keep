# 0044. One app calendar for weeks; Custom and All time as periods without bounds of their own (2026-11-19, KEEP-029)

Status: Accepted

**Decision:**

- **First day of week** is a device setting (`UserDefaultsKey.firstWeekday`, not synced, like Date
  format): System default or one of the seven days. `AppCalendar` (CoreUtilities, Container key
  `appCalendar`) owns it and is the only source of the calendar weeks are computed with:
  `Calendar.current` with `firstWeekday` overridden. It publishes `calendarDidChange` after a change and
  after locale or time-zone changes, the same pattern as `AppDateFormatter`.
- **CoreUI stays free of CoreUtilities.** A feature hands its period switcher a `PeriodCalendar`
  (`current` closure + `changes` publisher) built from `AppCalendar`, as it hands it a
  `DatePeriodFormatter` built from `AppDateFormatter`. Every `SelectedPeriod` calculation takes the
  calendar as a parameter (`dateRange(calendar:)`, `shifted(by:calendar:)`, `containing(_:kind:calendar:)`).
  When the calendar changes, a selected week is rebased: the current week stays the current week, another
  week becomes the one around its middle day.
- **Date pickers and charts** get the same calendar through `.environment(\.calendar, …)` at the
  `MainTabView` root.
- **`SelectedPeriod.custom(start:end:)`** holds whole days, both included. `shifted(by: -1)` is the
  preceding range of equal length, which Overview's trends compare with.
- **`SelectedPeriod.allTime`** has no bounds of its own. Its `dateRange` is `distantPast…distantFuture`,
  so the unchanged date predicate keeps every transaction; titles and charts use
  `resolvedRange(allTimeBounds:)`, where the bounds are the earliest and latest transaction dates read by
  `TransactionRepository.getTransactionDateBounds(predicates:)` (one SQL `MIN/MAX`) during the screen's
  own load, so they follow that screen's refresh triggers. The range ends on the later of today and the
  latest transaction. All time has no previous period.
- Custom and All time aren't remembered across launches.

**Why:** week logic used `Calendar.current` in several packages (switcher, trends, chart labels), so a
user setting had to reach all of them; one injected source with a change signal keeps them consistent
and testable with fixed calendars. Keeping the bounds out of the period value keeps `SelectedPeriod`
synchronous and `Hashable` for navigation (drill-downs carry it in destinations).

**Rejected alternatives:**

- *Replacing `Calendar.current` (swizzling, or setting `firstWeekday` on a global calendar):* not
  supported by Foundation, and would also change system formatting the app doesn't own.
- *Reading the setting from `UserDefaults` inside CoreUI:* breaks the CoreUI → CoreUtilities boundary and
  gives no change signal for open screens.
- *`.allTime(DateInterval)` carrying its bounds:* the bounds change with every add, delete or sync, so the
  period value would go stale in navigation destinations and need re-resolving anyway.
- *Loading every transaction to find the bounds (as Export does):* reads the whole table for two dates.

## Update (2026-12-28, KEEP-136): a main-actor calendar

`AppCalendar` is `@MainActor @Observable` (ADR 0074). It streams the calendar through `calendarUpdates()`
in place of `calendarDidChange`, and `PeriodCalendar` is the `current` closure alone: the screen's view model
follows the stream and tells its switcher. Work off the main actor takes a `Calendar` value from its caller.
CoreUI does depend on CoreUtilities now (ADR 0016's update), but the switcher still gets the calendar as a closure.

Rejected: keeping `calendar` readable from any thread. It took `@unchecked Sendable`, a lock and a second
copy of the setting, and nothing reads it off the main actor.
