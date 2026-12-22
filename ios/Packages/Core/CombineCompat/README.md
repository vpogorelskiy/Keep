# CombineCompat

One import for publishers on both platforms. On iOS it re-exports Combine. On Android, where Combine is missing, it
re-exports OpenCombine, OpenCombineDispatch and OpenCombineFoundation (ADR 0076). A file writes
`import CombineCompat`, with no `#if canImport(Combine)` switch, and this manifest is the only one that names OpenCombine.

Use it in any package built for Android. Packages that only run on iOS can keep `import Combine`.

| File | Contents |
|---|---|
| `Exports.swift` | The platform switch and the `@_exported` imports |
| `Publisher+MainQueue.swift` | Android only: `receive(on:)` with a `DispatchQueue`, as Combine has it |
| `Publisher+Updates.swift` | `updates()`: a publisher's values as an `AsyncStream` that keeps the newest unread one (ADR 0074) |
| `AnyPublisher+Following.swift` | `AnyPublisher.following`: an `AsyncStream` republished for a consumer that still takes a publisher |

`ValueObservation+OpenCombine.swift` stays in SQLiteStore because it depends on GRDB.

CombineCompat depends on nothing in the repo. Once nothing imports it any more (KEEP-133, KEEP-134 to 136), delete the package.
