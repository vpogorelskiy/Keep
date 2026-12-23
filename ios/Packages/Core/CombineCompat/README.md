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

The domain and storage packages don't use it: since KEEP-133 their streams are `AsyncStream`s. What is left are the use cases
and view models that still expose publishers, which read those streams through `AnyPublisher.following`. That bridge lives
only here (KEEP-195). KEEP-134 and KEEP-136 move the rest off publishers; once nothing imports CombineCompat, delete the package.

CombineCompat depends on nothing in the repo.
