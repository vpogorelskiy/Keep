# 0074. View models on `@Observable`, repository streams on `AsyncStream` (2026-12-20)

Status: Accepted (KEEP-128, pilot on Tags). The rest of the app follows in KEEP-133 to KEEP-136, after the
go/no-go decision on the Android app (KEEP-113). The rules are in `.claude/rules/ios/swift-style.md` → "State"
and `swift-correctness.md` → "State and main actor".

**Decision:**
- **View models** are `@MainActor @Observable final class`, without Combine, and get their services through
  `init(deps:)`. Private state that no view reads is `@ObservationIgnored`.
- **Views** own their view model with `@State`.
- **Streams** are functions that return `AsyncStream`, at the repository (`tagUsageUpdates()`) and the use case.
  - Each call makes its own stream: the current value first, then every change.
  - Values are whole snapshots, so only the newest unread one is kept.
  - The stream has no error case. A failed read is logged where it happens, and the reader keeps what it has.
- **Subscriptions** are a `for await` loop in an `async` method that the view calls from `.task`. SwiftUI cancels it
  when the view goes away, and a view that comes back reads again and gets the current value.
- **Until KEEP-133,** `ObservedQuery` still holds its value in a Combine subject, and a consumer that needs a publisher
  gets one from `AnyPublisher.following` in CombineCompat (Settings' tag count).

**View model inits only store and bind.** With `@State` this is a requirement, not a preference. Measured with
Xcode 27.2 in a macOS test program that rendered a view five times:

| How the view gets its model | Instances created |
|---|---|
| Default value of the `@State` property | 1 (`@State` is a macro with lazy storage) |
| Passed through the view's `init`, as the views factories do, also with an `@autoclosure` | 5; SwiftUI keeps the first |

`@StateObject` with the `@autoclosure` creates one. A model whose init has to do real work is created in `.task` instead.

**Why:** Skip Fuse, which would build the Android app from this code, has no Combine. The change also pays off on iOS
alone: a view re-renders only when a property it reads changes, and the subscription's lifetime is the view's.
`@Observable` needs iOS 17, the app's minimum.

**Rejected alternatives:**
- *OpenCombine:* keeps the code as it is, but adds a third-party copy of a framework Apple has moved on from, and every
  stream on Android would depend on it. It stays the stopgap if the migration turns out too expensive.
- *SkipModel's `ObservableObject` and `@Published`:* publishers are limited to `Failure == Never`, and whether they work
  under Skip Fuse is unverified. View models would stay on the older model on both platforms.
- *`some AsyncSequence<Element, Never>` instead of `AsyncStream`:* hides the concrete type, but the typed failure needs
  iOS 18.
- *GRDB's `ValueObservation.values(in:)`:* it notifies on its own schedule, so a repository method could return before
  readers get its write. `ObservedQuery.reload()` guarantees the value is published first.
- *Combine's `publisher.values`:* still a Combine type in the API. With a `PassthroughSubject` it also loses values sent
  while the reader is busy (measured; a `CurrentValueSubject` keeps the newest).
- *Migrating one of the two Tags view models:* both read the same stream, so the other would have needed a bridge.
