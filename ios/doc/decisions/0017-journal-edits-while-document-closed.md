# 0017. Edits made while the document is closed are journaled (2026-11-02)

Status: Superseded by [0033](0033-blocking-recovery-instead-of-journal.md)

**Decision:** When the Automerge document can't be opened (still opening, waiting for iCloud, failed, or cancelled by the user), the app stays fully editable from SwiftData. Document writes go to a persisted journal (`PendingDocumentWrites`, via the `DeferredDocumentStorage` decorator) and are replayed in order before any later document call and before hydration once the document opens. A failed or cancelled open never writes to the file being opened.

**Why:** The product requirement is that Cancel on the opening progress means "as if I never tried": the user keeps viewing and editing their data. Dropping those edits (the old behavior: the next full rehydrate rebuilt SwiftData from the document) would lose data.

**Rejected alternatives:**
- Read-only mode while the document is closed: contradicts "Cancel = as if never tried".
- Recreating an empty document when an open fails: destroyed synced data (an evicted iCloud file, a file from a newer app version).
- Falling back to the sandbox file when the sharing bookmark doesn't resolve: shows stale data and silently stops syncing.
