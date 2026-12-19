# 0033. A blocking recovery screen replaces the journal of edits made while the document is closed (2026-11-10)

Status: Accepted. Supersedes 0017.

**Decision:** Transactions are only stored in a valid local or shared file. There is no "failed but editable" state.

- **Writes.** `SyncWriteGate` holds repository writes while the launch or a user-chosen open runs, and refuses them before they touch SwiftData when no valid document is open. Writes are released after the launch refresh, not when the file opens. During a retry from the recovery screen the gate keeps refusing, so a Siri intent can't hang. Tags and frequent transactions are derived, SwiftData-only data and, like favorites, stay outside the gate.
- **Recovery screen.** One blocking screen (`DocumentRecoveryScreen`, Penpot page "Budget Recovery") shows when the shared file can't be used or Premium has expired, after dismissing everything presented. Every failure with Premium active is the same case, with Try Again as primary. The cause doesn't change the options: a passing failure can't be told reliably from a lasting one, and Try Again is the only default that can't split a shared budget. Every failure is retried silently on foreground.
- **Premium.** The store no longer acts on premium. Expiry is read once at launch and nothing moves until the user chooses; the link is kept. An expiry during the session waits for the next launch.
- **Opens the user didn't start** show no overlay and block no touches, and have a 15-second time limit over the whole open. The overlay with Cancel is only for a file the user chose.
- **Launch refresh.** The document heads SwiftData last reflected are remembered. On open the difference is applied, or everything is rebuilt when they are unknown. Heads are saved only after an apply: older heads just re-read entities, newer ones would hide changes. Opening a file forgets them, because the file replaces the data on this device: SwiftData rebuilds from it fully.
- **Writes and the re-check.** The foreground re-check, and the one after a failed repository write, run inside the write gate and refuse writes in the same step, so no write can reach SwiftData after the document closes. When SwiftData can't be rebuilt after a failed write, the reflected heads are forgotten so the next open rebuilds it fully.
- **Automatic local repair** rebuilds a local file that can't be opened without asking, also when SwiftData is empty: the result is an empty local file, and the old one stays as `.backup.wg` (decided 2026-11-11).
- **Rebuild from SwiftData** writes a new document, never touches the shared file and clears the link only after success. It serves Save to New iCloud File, Use Local Storage from a broken file, automatic local repair, and snapshots when no document can be read. When the file is readable, moving to local storage copies it instead, which keeps the history.
- **Snapshots** of the current data go to Application Support/Snapshots for 30 days before data is replaced. A failed snapshot stops the replace. Erasing data takes no snapshot and removes the existing ones, because it is a request for the data to be gone.

**Why:** Journaled edits could land in a different or older file, and replay writes whole entities, which reverts other devices' changes. The state after re-linking was unpredictable. The banner covered the toolbar, Settings had no way out with a broken link, and a Premium lapse silently moved the user to local storage and dropped the link.

**Rejected alternatives:**
- Keep the journal and make replay smarter: replay can't know which file the edits were meant for, and field-level replay still applies edits made against stale data.
- Read-only mode while the document is closed: the user still can't reach a valid store, and it leaves two kinds of "not working".
- `fullScreenCover` for the screen: it can't present until open sheets finish dismissing, so it races them.
- A separate `UIWindow`: the file pickers would need their own presentation chain.
- Separate "broken" and "temporary" cases with different default actions: see above. A wrong guess with Save to New as default would split a shared budget.
- Reusing `resetToNewDocument` to rebuild: it is the erase path, and its `.all` change would rebuild SwiftData from an empty document.
- Recording heads on background as well: an external merge not yet applied would be recorded as applied. Replaying this device's own writes is cheap, because the id sets match and no rebuild is forced.
