---
id: KEEP-085
title: Quick Look preview for budget files (.keep)
status: To Do
assignee: []
created_date: '2026-11-12T10:44:00Z'
updated_date: '2026-12-07T13:20:00Z'
labels:
  - design
milestone: m-5
dependencies:
  - KEEP-017
type: feature
project: ios
ordinal: 71000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Follow-up to KEEP-017 (Shared access). Today a `.wg` budget file shows only a generic page (name and size) wherever iOS previews it: Show in Files, Mail and Messages attachments, AirDrop, and Quick Look in Files. A Quick Look preview extension lets people see what a budget is before they open or import it.

**Mockups:** to draw on Penpot page "Shared Access" (or a new page "File Preview"), light + dark.

### Behaviour

1. **Quick Look preview extension** (`QLPreviewProvider`) for the `.wg` type (`com.vpogorelskiy.keep-document`): budget name (file name), number of transactions and accounts, last change (file modification date), and whether the file is shared (from iCloud's details when available).
2. **No financial data:** no amounts, balances, account or category names. Previews appear in Mail, Messages and notifications, so they follow the Privacy First principle (root `AGENTS.md`).
3. Tapping a `.wg` in Files keeps opening Keep directly (the app owns the type); the preview shows in Quick Look contexts: Mail/Messages/AirDrop attachments, Show in Files (`shareddocuments://` file path), and Quick Look from the Files context menu or Info pane.
4. **Unreadable or newer-format files** show a short neutral message (matching the Couldn't Open / Update Required wording) instead of failing.
5. **Optional:** a thumbnail extension (`QLThumbnailProvider`) so `.wg` files get a recognisable icon in Files folder lists.

### Notes

- New app extension target(s) in `ExpenseTracker.xcodeproj` with their own Info.plist and entitlements; they run out of process and must not touch the app's data or SwiftData.
- Read the document read-only and cheaply: count entities per collection and honour tombstones (see `docs/contracts/sync-document.md`), reusing AutomergeStore's reading code or a small shared reader; respect `formatVersion`.
- Strings in all 20 locales; preview layout supports Dynamic Type and dark mode.
- Verify on a device: which contexts show the preview depends on the iOS version.

### Out of scope

- Changing what a tap in Files does, or the Show in Files destination (kept as in KEEP-017).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Quick Look shows the budget name, transaction and account counts, last change and shared state for a .wg file in Mail, Messages, AirDrop and Files.
- [ ] #2 The preview never shows amounts, balances, or account, category or transaction names.
- [ ] #3 Unreadable and newer-format files show a neutral message instead of an error.
- [ ] #4 Tapping a .wg in Files still opens Keep directly.
- [ ] #5 Unit tests cover the read-only summary (counts, tombstones, format version); light/dark screenshots match Penpot.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
