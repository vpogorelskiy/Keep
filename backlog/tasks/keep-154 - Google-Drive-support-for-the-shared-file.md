---
id: KEEP-154
title: >-
  Google Drive storage provider for the space file, shared Swift code for iOS
  and Android
status: To Do
assignee: []
created_date: '2026-11-06T14:12:00Z'
updated_date: '2026-12-29T10:11:00Z'
labels:
  - sync
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-127
  - KEEP-142
  - KEEP-203
references:
  - ios/doc/decisions/0013-single-file-automerge-sync.md
  - docs/contracts/sync-document.md
  - https://developers.google.com/drive/api/guides/manage-uploads
  - https://developers.google.com/drive/api/guides/api-specific-auth
type: feature
project: shared
ordinal: 20500
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Promoted from DRAFT-010 on 2026-12-01 as part of the Android (Skip) plan. **Base branch:** `skip` (label `skip-branch`).

### Goal
A space can live in the user's Google Drive and sync through the Drive REST API on both iOS and Android. The provider is written once in Swift on top of the provider seam from KEEP-127.

### Why
- **Product principles:** a group of Android-only users must not need Apple services, and iCloud is one provider among others (ADR 0013). SAF (KEEP-142) reaches Drive only through the Drive app's DocumentsProvider, which doesn't offer conditional writes and can delay uploads.
- **Reuse:** with Skip, one Swift implementation (URLSession + the Drive v3 REST API) serves both apps. Only sign-in differs per platform.

### Scope
1. **Provider:** read the file with its `etag`/`version`; write conditionally (`If-Match`); on 412 (precondition failed), download, merge with the sync-document core and retry with a capped number of attempts. Poll for remote changes (`changes.list` or the file's `version`) on resume and on a timer while open.
2. **Sign-in and scope** behind a seam: Google Sign-In on iOS (ASWebAuthenticationSession / GoogleSignIn SDK), Credential Manager / Google Identity on Android. Use the narrowest scope (`drive.file`: only files the app created or the user opened with it). The token stays in the Keychain / Android Keystore; no Keep server.
3. **Sharing:** members open a file shared with them through Drive's own sharing (the Drive picker or an "open with" link). Write down how a second person gets `drive.file` access to someone else's file; if the scope doesn't allow it, decide in the plan (the Picker API grants per-file access).
4. **Screens:** "Google Drive" in the create / open / switch-space flows on both platforms, plus signed-out and token-expired states.
5. **Docs:** an ADR (provider choice, scope, conflict model), `docs/contracts/sync-document.md` (what a Drive writer must do), and the privacy policy and App Store / Play privacy answers (data goes to the user's own Drive; Keep sees nothing).

### Failure paths
Offline, token expired or revoked, file deleted or unshared, 412 retry exhausted (data kept locally, a visible "not synced" state), rate limits (backoff), a corrupt file (the existing recovery).

### Known gaps in the seam (from KEEP-127)
The merge-and-retry loop is ready, but the seam needs these changes before a Drive provider fits. Details: ADR 0073, "Known gaps".
1. **Local file:** a `SpaceFileProvider` also owns the device's local file, and the store gets one provider for its lifetime. Delegate the local file to `AppleSpaceFileProvider`; to offer iCloud and Drive side by side, add a provider that picks one by the active link. Android also needs a provider for its app-private local file; KEEP-142 describes only files the user picks.
2. **Integration uses the concrete type:** the `spaceFileProvider` factory returns `AppleSpaceFileProvider` because `SpaceFileInspector` needs its internals. Drive needs its own `SpaceFileInspecting` implementation.
3. **Locations are `URL`s** in the seam and in `CloudSharingConfigurable`; Drive has file ids. This reaches the sharing screens.
4. **Synchronous calls:** at least `createLinkedFile` has to become `async`, with its call in `AutomergeStoreImpl`.
5. **Offline writes (decide in the plan):** a `write` that uploads directly fails offline as `saveFailed`. Suggested: write to a local cache and upload later; a 412 found during that upload is delivered through `spaceFileDidReceiveRemoteContents`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On iOS and Android the user can sign in with Google, create a space in Drive or open an existing .wg file there, and the app reopens it after a restart
- [ ] #2 Edits made at the same time on an iOS and an Android device both end up in the file: a 412 on upload leads to merge and retry, covered by unit tests with a fake Drive client
- [ ] #3 A second Google account the file is shared with can open and edit it
- [ ] #4 Offline, signed-out, token-revoked and file-gone each show a defined state and are logged and tracked
- [ ] #5 ADR, docs/contracts/sync-document.md and the privacy texts describe the Drive provider and its scope
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
