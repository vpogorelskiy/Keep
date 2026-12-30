# 0086. Android keeps a shared space in a document the user picks, with a working copy of its own (2026-12-29)

Status: Accepted (KEEP-142). Extends 0073 (storage-provider seam); follows 0033 (failed opens never write) and
0084 (Android's composition root).

**Decision:**
- **A shared space is a document the user creates or picks with the system picker** (Storage Access Framework): on the
  device, on an SD card, or in any cloud app with a documents provider. The app keeps the document's `content://` address
  and a persisted permission, the counterpart of iOS's bookmarks.
- **`Services/DocumentFileStorage`** is the `SpaceFileProvider` for it. It is Foundation only, never imports Automerge, and
  reaches documents through a small protocol, `DocumentAccess` (metadata, read, write, permission). The local file stays
  with `LocalSpaceFileProvider`. The Android calls are one Kotlin class in the app module (`DocumentResolver`), wrapped by
  `AndroidDocumentAccess`.
- **A write is read, compare, merge, write.** These documents have no conditional and no atomic write. A write first reads
  the document; if its bytes aren't the ones last merged, nothing is written, the store merges and tries again, at most
  three times. The version is the bytes themselves; modification date and size only save a read while checking, for at
  most five minutes, because some apps change a file without its provider noticing.
- **A working copy in the app's storage.** Everything to be written goes there first, atomically. The copy stays until the
  space is left, and is offered for merging (`conflictCopies()`) the next time the document opens. It brings back a change
  whose write failed or was cut off, and one that another device overwrote. It is merged only when it shares history with
  the document. Leaving a space removes only that space's copy, because another one's can have changes that are nowhere
  else; erasing all data removes every copy (`removeKeptChanges()`). A copy that can't be read or merged is tracked and
  set aside before the next save would replace it.
- **An interrupted write is recognized, everything else is left alone.** A document that holds just the start of what this
  device was writing is written again. That is the copy, or the bytes of the running write, kept next to it when a
  compacting save replaces the copy meanwhile. Any other unreadable document stays as it is. An empty file counts as
  unreadable on every platform: a write empties the document first, and Automerge would read no bytes as a new space.
- **A save waits only for the working copy** (`SpaceFile.keepChanges()`). The shared document is written in the background,
  one write at a time (`BackgroundWrites`); changes made meanwhile lead to one more write. They also finish, merge included, after the user has switched to another
  space.
  A write that fails isn't a failed save: saving again would duplicate the entity. Shared access says "Syncing…", then
  "Not saved to the file yet. Trying again." It is retried on resume, on the next check, the next save and on close.
- **Other devices' changes** are looked for on resume, every 30 seconds in the foreground, and when the provider reports a
  change. The document is read before the check that holds back saves (`readOpenFileAhead()`), so a slow provider doesn't
  hold them up. Merged contents are written back only when the document lacks something of this device.
- **The screens are the shared ones.** Shared access, the recovery screen and the "Opening your data…" overlay live in
  SharedAccess; `SharedSpaceStorage.pickedFile` selects the wording and hides what only iCloud offers (inviting people,
  roles, sharing the file).

**Why:** Any app with a documents provider works, without an account in Keep and without a vendor's API, and iOS and
Android can open the same file. The merge makes a lost race harmless as long as each device keeps what it wrote.

**What isn't guaranteed:** another writer can still get in between the read and the write and be overwritten. The document
then lacks its change until that device opens or checks the file again and merges its own copy back. Nothing is lost for
good unless that device's copy is gone too (app deleted, space left).

**Google Drive's app as the provider** (emulator, 2026-12-30): it keeps its own copy of the document on the device. Creating
took about 2 seconds, a save about half a second, and an edit and a restart in airplane mode worked, so being offline at
launch didn't lead to the recovery screen. A version uploaded on the web was merged when the app came back to the
foreground, and within two minutes while the app stayed open (one measurement; the app checks every 30 seconds, the rest is
Drive's).

When a document changes both offline on the device and on the web, Drive uploads the device's version over the web's one,
without a second copy or a warning (versions 2.23.251 and 2.26.502). The changes of the web's version are then missing from
the file until the device that made them merges its copy back, which the contract provides for; a later upload that had
them was merged and written back. Drive 2.23.251 also stopped uploading the document after such a conflict, while its
provider kept accepting saves; 2.26.502 didn't. The provider doesn't tell whether an upload is due, so "Synced" on Android
means that the provider has the change, not that the cloud has it.

**Rejected alternatives:**
- *Modification date and size as the version:* providers round or omit them, so a change could be missed and overwritten.
- *No working copy, failing the save instead:* the change would be in the local store but not in the document. The next
  launch would rebuild the store from the document and lose it. iCloud's local copy hides this on iOS.
- *Writing the shared document before the save returns* (as first built): with a provider that took 8 seconds per read, the
  form stayed open for 8 seconds.
- *A journal of unwritten changes* (rejected in 0033 too): the working copy is the same document's history, merged by the
  same code.
- *Android screens of their own:* two sharing flows to keep in step.
- *Google Drive's API now:* a vendor account and its own sign-in; it stays an optional extra (KEEP-154).

**Consequence:**
- The Kotlin class can't be unit-tested: `skip android test` starts no JVM. Its behavior is checked on an emulator.
- A result of the system picker is lost if Android ends the app meanwhile; the user picks again.
- A document that became view-only stays "not saved to the file yet"; the changes stay on the device.
- iOS changes in three ways: it no longer writes a merged file back when the file already has everything, it opens an
  empty file as damaged (recovery screen) instead of as an empty space, and it tracks conflict copies it can't merge.
- Copies of spaces that are never opened again stay in the app's storage until all data is erased or the app is deleted.
