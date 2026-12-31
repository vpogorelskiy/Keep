---
paths:
  - "ios/**/*.swift"
  - "shared/**/*.swift"
  - "android/Sources/*FileStorage/**/*.swift"
  - "android/Sources/ReminderAlarms/**/*.swift"
  - "android/Sources/SpeechInput/**/*.swift"
  - "android/Tests/**/*.swift"
---

# Swift correctness: what reviews keep finding

Write the code so `ios-review-pr` has nothing to report. Items marked **(checked)** are flagged by the edit
hook and `bundle exec fastlane lint` on changed lines; silence one only with
`// swiftlint:disable:next <rule>` plus the reason. Layout and naming: `swift-style.md`.

## State and main actor

- ViewModels are `@MainActor`. Write observed state only on the main actor, never from `Task.detached` or a background
  actor (Settings sheet freeze, KEEP-017).
- An `@Observable` ViewModel is owned with `@State`. Passed through the view's `init`, it's created again on every
  rebuild and SwiftUI keeps the first, so its `init` only stores and binds: no subscriptions, reads or `Task`s
  (ADR 0074).
- A `for await` loop over a repository stream runs in the view's `.task`, not in an unstored `Task` (it would keep the
  ViewModel alive). `.task` runs again when the view comes back, so the loop must cope with a second first value.
- `.task` also runs again after a pushed picker closes: a form's one-time load goes in its own stored task, started once,
  or it overwrites what the user entered (`AddFavoriteViewModel.observe()`).
- `.task` doesn't run again when a sheet over the screen closes: a screen that must show the sheet's changes follows
  their streams.
- A factory that returns a view and its router context is called in a host view's `@State` (`AccountFormHost`): the
  host keeps the first pair, but the factory runs on every `init` of the host, so it and the view model's `init` only
  store and bind. For a factory with side effects, use a lazy `@Observable` holder in `@State` (`TransactionFormHost`).
- A pushed screen cancels the `.task` of the one it covers. A one-time load marks itself done only when it finished, so a
  cancelled one runs again on return and a finished one doesn't overwrite what the user entered. A message posted for the
  covered screen must wait for it: a stream without a current value would drop it.
- Don't build a ViewModel inside `body` or a sheet's content closure: each redraw makes a new one, and the screen's
  `.task` and its router can end up on different instances.
- A consumer that must act in the same run-loop turn (the privacy cover before the app switcher's snapshot) gets a
  synchronous handler called from `didSet`; a stream delivers a turn later (`AppLockController.onStateChange`).
- No heavy work in `body`; derive it in the ViewModel.
- A `start()` that must run once guards on its own flag, set only when the load finished, not on whether a
  collection or task is still empty.
- A ViewModel that derives figures from other data (categories, currencies, accounts) reloads when that data
  changes, not only on its own entity's stream.
- A form that awaits more work after its save succeeded (a lookup, a follow-up question, another write) keeps
  Save disabled until it closes or shows the next alert: the save state is over by then, and a second tap
  saves again (KEEP-104).

## Async work

- Work tied to a view goes in `.task` / `.task(id:)`, cancelled with the view, not
  `.onAppear { Task { … } }` **(checked)**.
- Loads that can overlap are cancelled or serialized: keep the `Task` and cancel the previous one, or compare
  a request id, so an older load can't overwrite newer data.
- Under `.task` cancellation is routine: **every** `catch` on that path handles `CancellationError` first
  (keep the shown data, show no error, log it at `.info`), not just the first await.
- Don't leave a throwing unstored `Task { }`: its error goes nowhere. Catch inside it.
- An `await` on outside readiness (hydration, a document opening, a permission prompt) needs an exit for
  the state that never comes (unavailable, failed) and for cancellation; a bare continuation that only
  resumes on success hangs its caller forever (KEEP-077: reminder taps while the space couldn't open).
- Work that grows with a user-chosen or synced range (days, buckets, queries per bucket) is bounded or
  computed from the two ends; don't list every day of a range just to count them (KEEP-029: a Custom range
  of centuries looped per day on the main actor).

## View identity

- `ForEach` uses stable ids, never `.indices` of a collection **(checked)**.
- An `if`/`else` that swaps a view resets its state; prefer a modifier with a condition.

## Accessibility

- Text uses `AppFonts` / Dynamic Type text styles, not `.font(.system(size:))` **(checked)**. Size an
  icon (`Image(icon:)`) with a text style or `@ScaledMetric` (`AppFonts.custom` only in CoreUI/DesignSystem).
- Icon-only controls get an `accessibilityLabel`. Tap targets are at least 44×44 pt (`contentShape` + frame);
  toolbar items get theirs from the system, so don't enlarge their frame (it stretches the glass background).
- A name and a value: `accessibilityLabel(name)` + `accessibilityValue(value)`, not one interpolated
  label **(checked)**. Combine a row's parts with `.accessibilityElement(children: .combine)`.
- An inline message that appears (error, status) is announced (`AccessibilityNotification.Announcement`).
- Color is never the only signal (income/expense also differ by sign or icon).
- An `accessibilityIdentifier` on a container (ScrollView, card, sheet root) replaces its children's
  identifiers unless it follows `.accessibilityElement(children: .contain)`.
- A card that lays values and their captions out in a grid gets one built label (each value with its caption)
  and `.accessibilityElement(children: .ignore)`: `.combine` reads a grid row by row ("$2,340, $3,100, spent, plan").

## Appearance and localization

- Colors come from `ColorToken` / the asset catalog (`.onAccent` on accent fills), not `Color.white`,
  `Color.black` or `.white`/`.black` modifiers **(checked)**. No raw color either: `Color(red:…)`, `Color.red`,
  `UIColor.black`, `.tint(.green)`, `"#RRGGBB"` fail `scripts/check_raw_colors.py` (lint and Xcode Cloud).
  A dimming scrim is `AppColors.Background.dimming`. A real exception (e.g. a black UIKit layer shadow) carries
  `// raw-color: <reason>` on its line or the line above.
- An amount never truncates or wraps: next to a `Spacer`, give it `.fixedSize()` and let the neighboring text
  wrap (a scalable text there shrinks even with room); in a fixed-width column, `.lineLimit(1)` +
  `.minimumScaleFactor`.
- Strings and icons via `Strings.*` / `Icons.*` (icons through `Image(icon:)`, never `Image(systemName:)`); no concatenated sentences (use a format key); plurals
  in the string catalog; dates, numbers and money through locale-aware formatters.
- Text stored in the shared document that Android must reproduce exactly (tag names: use `TagName`) is
  lowercased with `lowercased(with: nil)` (root locale, like Kotlin `Locale.ROOT`), never `lowercased()`
  (no final sigma) or the device locale (KEEP-089).

## Money, persistence, privacy

- Money is `Amount` (storage.md); never compute it through `Double`. Conversions say which rate they used.
- A schema change gets a new version and migration (storage.md); never edit a shipped one.
- Numbers read from the synced document are untrusted input: bound them before arithmetic (Swift traps
  on overflow).
- New permissions need an `Info.plist` usage string; no secrets in `UserDefaults`.
- Required-reason APIs need a declared reason in `ios/Keep/PrivacyInfo.xcprivacy`. Declared now:
  UserDefaults (`CA92.1`) and file timestamps (`C617.1` + `3B52.1`: `contentModificationDate`,
  `attributesOfItem`, `stat`). A new category needs a new entry: boot time (`systemUptime`,
  `mach_absolute_time`), disk space (`volumeAvailableCapacity*`, `statfs`) or active keyboards. So does a
  new use that the declared reasons don't cover, such as an app-group `UserDefaults` suite (`1C8F.1`). The
  missing entry otherwise shows up only as an ITMS-91053 email after an upload.

## Failures are never silent

- No empty or comment-only `catch` **(checked)** and no `print` **(checked)**: log with `Logger` (context +
  error), and `trackError` where `analytics.md` asks for it (in presentation code and AppUI, a `catch` that
  logs `Logger.shared.error` without `trackError` is **(checked)**; say "not tracked" and why in a comment to opt out). A `catch` that only puts the error on screen
  (`self.error = …`) still logs it **(checked)**; the check sees only changed lines, so a new `try` added
  to an existing `do` needs its `catch` checked by hand (KEEP-029). An intentionally ignored error (e.g.
  `CancellationError`, also a bare `return` or `guard … else { return }`) gets a comment why and `.info` log.
- No `try?` on saving or decoding stored data **(checked)**; no `?? default` / `?? []` that turns a failed
  fetch or decode into plausible data. A missing exchange rate must not convert 1:1 unnoticed (KEEP-050), and a
  figure converted with rates isn't shown until the first rate load has finished (succeeded or failed and
  logged): rates that simply haven't arrived yet convert 1:1 too (KEEP-094).
- Read errors precisely: `canEvaluatePolicy` failing doesn't mean "no passcode" (KEEP-073). Map each error
  case you rely on; log the rest.
- `guard … else { return }` that skips required work logs or throws. `assert`/`assertionFailure` is never
  the only handling (gone in release). Resume every continuation and call every completion on error paths,
  exactly once: a start that throws first removes the observers that could answer later (a second resume traps; KEEP-150).
- An error while a sheet or long operation is open still reaches the user or the log; nothing just stops.
- A call that ends an operation (`finish()`, `stop()`) throws a failure that arrives while it ends. An empty result
  means there was nothing, never that it failed (KEEP-147).

### Ask, don't invent UI

Don't add an alert, banner or error screen that the plan or the Penpot design doesn't have. When a failure
path has no decision, **ask the user** how to handle it (log, `trackError`, inline message, alert, retry,
deliberate fallback) and record the answer in the task notes. Until then the minimum is a `Logger` entry
(plus `trackError` where required). Never swallow it.

## Tests and comments

- Changed behavior gets a unit test, error paths included; wait with `waitUntil`, not a fixed
  `Task.sleep` (unit-tests.md) **(checked)**.
- After changing behavior, grep for comments, `///` docs, READMEs and `doc/` text that describe the old one. When a
  screen moves or is renamed, the grep includes `.claude/rules/`, translator comments in `Localizable.xcstrings` and
  their source in `scripts/update_xcstrings.py` (KEEP-094).
- After moving code to another module or renumbering an ADR, grep comments, `///` docs, READMEs and `doc/`
  for the old module name ("Transactions' runner") and the old number (KEEP-100).
