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
- **Until KEEP-133** (done, see the update below), `ObservedQuery` held its value in a Combine subject, and a consumer that needed a publisher
  got one from `AnyPublisher.following` (Settings' tag count).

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

## Update (2026-12-22, KEEP-133): the domain and storage layers

CoreDomain, StorageApi, SQLiteStore and AutomergeStore no longer import Combine. Every repository and storage
stream is a function returning `AsyncStream`: `accountsUpdates()`, `pageUpdates(_:)`, `syncStatusUpdates()`,
`documentAvailabilityUpdates()`, `externalChanges()`, `LocalStoreHydrationService.storeChanges()`.

- **Two broadcasters in CoreUtilities** replace the subjects. `ValueBroadcast` holds a current value: a new reader
  gets it first, then each change, keeping only the newest unread value (`.bufferingNewest(1)`). `EventBroadcast`
  has no current value and keeps every event (`.unbounded`). A reader is registered and handed the current value
  under one lock, so no change falls between the two.
- **Snapshots vs. events.** Entity lists, sync status, page and summary are snapshots: a slow reader only needs the
  newest. External changes and store changes are events: each names different entities, so none may be dropped.
  Document availability is a snapshot read as a sequence of transitions (`.opening` → `.available` drives the
  open flow), so it is unbounded too and only sends a value that differs from the current one.
- **Delivery is no longer synchronous.** A Combine subject called its subscribers inside `send`. A stream buffers
  the value and the reader gets it on its next iteration. A repository method still returns only after its write
  is in every reader's buffer (`ObservedQuery.reload()`), which the tests check with the iterator.
- **Errors end the stream.** `pageUpdates` and `summaryUpdates` read GRDB's `ValueObservation.values(in:)`. A failed
  observation is logged and tracked (`docs/contracts/analytics-events.md`, Local store) and the stream finishes;
  the reader keeps what it showed. Cancellation ends it too and tracks nothing. A cancelled reader is removed
  from its broadcaster in `onTermination`.
- **The use-case bridge.** Feature use cases and some view models still expose publishers. They wrap the stream
  with `AnyPublisher.following { stream }` from CombineCompat (its only home, KEEP-195), each marked
  `TODO(KEEP-134/135/136)`; the bridge goes when those view models read the stream with `for await`.

**Rejected alternatives:**
- *Keeping Combine behind CombineCompat (OpenCombine on Android):* a spike on the `skip` branch built the storage
  packages with OpenCombine, so streams alone would work. SkipFuseUI has no `ObservableObject` support though, so
  the view models have to move to `@Observable` anyway, and their streams with them.
- *GRDB's `ValueObservation` for every repository:* it notifies on its own schedule, so a write could return
  before readers see it. Only page and summary, whose queries are built per reader, use it.
- *One generic `Broadcast` with a buffering parameter only:* the value and event cases differ in more than
  buffering (a current value, `sendIfChanged`), and two names say at the call site which one a stream is.
- *`AsyncChannel` (swift-async-algorithms):* a new dependency, and it has back-pressure instead of buffering, so a
  slow reader would block the writer.

