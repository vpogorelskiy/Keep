# StorageApi

The storage contracts features depend on, and the Factory keys they resolve. It has no package of the same
name behind it: two packages implement it, and Integration (the composition root) connects them.

| Contract | Implemented in |
|---|---|
| Repository keys (`accountRepository`, `transactionRepository`, …; their protocols are in CoreDomain) | `SQLiteStore` |
| `DocumentRecovering`, `DefaultDataSeeding` | `SQLiteStore` |
| `SyncableStorageProtocol`, `CloudSharingConfigurable`, `DocumentRebuilding`, `RebuildDocumentWriting`, `DocumentFailureSimulating` | `AutomergeStore` |
| `SpaceFileInspecting` | `AppleFileStorage` (`SpaceFileInspector`; the format check comes from `AutomergeStoreImpl.spaceFileContent(of:)`) |
| `DocumentDiagnosticsProviding` (`ALLOW_IAP_BYPASS`, the Data Store Inspector, KEEP-176) | `AutomergeStore` |
| `LocalStoreDiagnosticsProviding` (`ALLOW_IAP_BYPASS`, the Data Store Inspector, KEEP-176) | `SQLiteStore` |

`SQLiteStore` also uses the document contracts: its repositories write to the document through
`SyncableStorageProtocol`.

## Keys

`DI/Container+StorageApi.swift` declares the keys. Integration's `Container+StorageRegistration.swift` registers the
implementations before the first resolve. A key nobody registered stops with an error naming it, so a feature's
unit tests and previews register a mock for every storage key they resolve.

A new repository gets its protocol in CoreDomain, its key here, its implementation in `SQLiteStore` and its
registration in Integration.
