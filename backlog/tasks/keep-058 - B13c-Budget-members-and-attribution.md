---
id: KEEP-058
title: B13c Budget members and attribution
status: To Do
assignee: []
created_date: '2026-11-08T20:28:00Z'
updated_date: '2026-11-11T10:55:00Z'
labels:
  - sync
  - data
  - design
milestone: m-4
dependencies:
  - KEEP-017
project: ios
ordinal: 17500
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Post-release** (decided 2026-11-11): user attribution isn't needed for the first App Store release; it adds detail, use cases and possible bugs before then.

Part of the Calm Native redesign plan (private history), Phase B. Split out of B13a (KEEP-016) on 2026-11-08, because classifying incoming files doesn't need user identity. On 2026-11-11 everything about the user's own name moved here from B13b (KEEP-017): KEEP-017 shows only the owner's name as iCloud reports it and never asks for or stores a user name. Background: the Calm Native mockup review (private history), section 1a ("Knowing who created a budget and who is in it").

### Goal

Let people set their name, show who added each transaction in a shared budget, and keep that correct when someone renames themselves.

### Today

- `Transaction.createdBy` is a display name from `sharingUserName`, but nothing in the app sets that name (the Settings name row is commented out, and KEEP-017 adds no name UI), so it's almost always nil.
- `SDTransaction` has no `createdBy`, and `toDomain()` doesn't set it, so the UI can never read it.
- Edits pass `createdBy: nil` (`AddTransactionSheetViewModel`, `+Split`). Field-level diffs delete keys an entity no longer has, so editing a transaction should erase its author from the document (confirm with a test first).

### Behaviour changes

1. **Your name (moved from KEEP-017):**
   - A **Your name** row in Settings › Shared access (active state).
   - The Share Budget sheet asks for **Your name** next to the budget name when it's empty (asked once).
   - After Join, Use on This iPhone or Use This File, the app asks for the name when it's empty (not after Open a Copy).
   - The name first lives in `sharingUserName` on the device and is then written to the user's `members` entry (item 4).
2. **Keep the author through storage:** add `createdBy` to `SDTransaction` in a new SwiftData schema version, map it in both directions and during hydration.
3. **Editing keeps the author:** an edit never clears `createdBy`.
4. **Who is in the budget:** a `members` record in the document root with one entry per person who opened the budget in Keep (user id, display name, `joinedAt`).
5. **User id:** choose and record the scheme in an ADR. Candidates: a random per-install id (no new capability; one person's two devices count as two members) or a hash of `CKContainer.fetchUserRecordID()` (needs the CloudKit capability in all three entitlements files, can fail offline or signed out, Apple-only, which matters for the planned Android or Flutter app). Used for labels only; permissions always come from iCloud's role and read-only flag.
6. **Attribution:** `Transaction.createdBy` stores the user id and the display name comes from `members`, so renaming yourself updates past transactions. Existing name-only values keep showing as they are.
7. **UI in shared mode:** transaction details show "Added by Alex"; rows can show the author's initial when it isn't you.

### Out of scope

- A full participant list from iCloud (not available for iCloud Drive files without CloudKit).

### Open questions

- Mockups for the Your name row and prompt, the name field on the Share Budget sheet, "Added by" and the row initial.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The user can set their name in Shared access; it's asked once when sharing and after Join or Use when empty, and never after Open a Copy.
- [ ] #2 A transaction's author survives save, hydration from the document, sync to another device and later edits (unit tests).
- [ ] #3 Renaming yourself updates the author shown on past transactions.
- [ ] #4 Older files and transactions with a name-only or missing author open normally.
- [ ] #5 The document contract and an ADR for the user id scheme are updated.
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
