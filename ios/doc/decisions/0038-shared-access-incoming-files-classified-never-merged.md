# 0038. Shared access: incoming files are classified before anything is shown, and never merged (2026-11-11)

Status: Accepted (KEEP-017)

**Decision:**
- **One feature module.** Settings › Shared access, its sheets and the sheets for `.keep` files opened from
  outside the app live in `SharedAccess` + `SharedAccessApi`. AppUI only composes them
  (`SharedAccessViewsFactory`, `IncomingFileHandling`) and presents the incoming-file sheet as
  `SheetDestination.incomingFile`, in place of Settings, waiting while a form with input is open.
- **Classify first.** `BudgetFileInspector` (AutomergeStore) downloads the file if needed and reads, without
  opening it as the store or writing to it: `isUbiquitousItem`, `ubiquitousItemIsShared`, the user's role,
  the owner's name, the permission, the modification date, and whether the bytes are a document this app
  can read. `IncomingFileClassifier` turns that, Premium and the local data into one case:
  `alreadyActive`, `switchShared`, `join`, `useOwnFile`, `copy`, `invitationRequiresPremium`,
  `viewOnlyShare`, `unreadable`, `newerFormat` (plus a downloading state). One sheet per case; the last
  file to arrive wins. A file arriving while the recovery screen is up goes through its overwrite prompt.
- **Never merge.** Opening a file replaces the data on this device (after a snapshot, as before) or, for a
  copy, replaces the local file with the copy (`openCopyLocally`). No document-history comparison.
- **Names and permissions come from iCloud only.** The app asks for no user name and stores no user id
  (KEEP-058, post-release). With no owner name, rows are hidden and titles use a neutral form; with no
  permission, the file counts as editable.
- **View only shares are refused**, not supported: iCloud's share sheet offers View only and the app
  can't hide it, so a View only share gets a sheet whose only action is Open a Copy. A joined file the
  owner later changes to View only fails like any file this iPhone can't use, and the recovery screen
  handles it.
- **Leave, for the owner too.** Leave Shared Budget (owner or participant) and Keep Only on This iPhone
  (an own iCloud file nobody else can open) switch this iPhone to its own copy (the existing copy-to-local
  path, after a snapshot). The file in iCloud is never changed or deleted. The app can't end other
  people's access, so the owner's action isn't called "Stop Sharing": its confirmation says the people
  invited keep editing and points to Files (Show in Files), where the owner stops sharing. When they do,
  the screen shows the file as not shared (`ubiquitousItemIsShared` is false for an iCloud file).
  Ending sharing from inside Keep is KEEP-087 (share sheet check, possibly Delete Shared Budget).
- **Share in two steps.** The budget name, then the file is created in the app's iCloud Drive folder and
  the system share sheet opens (Choose Another Location exports through the system picker). The system
  sheet can't carry a hint, so "choose Collaborate, keep Can make changes" sits on the sheets before it.
- **Document format version.** New documents get a root `formatVersion` (1). A file with a higher version
  is `newerFormat`; a file without the key is version 1. Opening never writes the key into a file.

**Why:** The old flow showed one vague "Replace Local Data?" alert for every file, a bare paywall to Free
users, and offered nothing for the same file, another shared file, a plain copy or a View only share.
Sharing took six steps through the document browser.

**Rejected alternatives:**
- *Merge a reopened budget with local data:* needs a same-budget check and makes the outcome hard to
  predict; kept as a draft (DRAFT-024).
- *Stop Sharing moves the owner's file to Trash:* other people would lose the budget mid-use; there is no
  API to end an iCloud Drive share without CloudKit.
- *A "Stop Sharing" button that only switches this iPhone to local storage* (the first version): the label
  promised that other people lose access, which the app can't do.
- *Letting the owner choose between going local, deleting and going local, or deleting and saving a new
  file (with a switch):* too many file-level choices at a rare, high-stakes moment, and a switch that
  changes what a destructive button does. Files' own Stop Sharing covers "remove their access" without
  deleting anything; a separate Delete Shared Budget is left to KEEP-087.
- *A View only mode in the app:* hides add/edit everywhere for a case the app can simply refuse.
- *Asking for "Your name" and storing a user id now:* attribution isn't needed before release (KEEP-058).
- *Keep the screens in Settings and the sheets in AppUI:* both grew large and share the same strings,
  icons and classification; a module keeps them testable together.
- *A version check by trying to parse:* a newer format that still parses would open and lose fields.

**Consequence:** `IncomingFileClassifierTests` cover every case; UI tests and screenshots use
`--ui-shared-access-case` (`SharedAccessPreviewCase`) instead of real iCloud files. Collaborate mode and
the iCloud role/permission values need a check on a device.
