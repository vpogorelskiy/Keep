---
id: KEEP-188
title: 'Shared access: show the sharing status again, kept live by observing the file'
status: To Do
assignee: []
created_date: '2026-12-16T12:59:00Z'
labels:
  - sync
milestone: m-4
dependencies:
  - KEEP-091
priority: medium
type: enhancement
project: ios
ordinal: 132000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Brings back what KEEP-091 removed for 1.0, this time kept up to date by observing the file's sharing status through the system API instead of reading it only when a screen appears. Also covers a participant who loses access while the app is open (KEEP-091's original part 1).

### What KEEP-091 removed for 1.0 (restore from its PR)

- Shared access screen: the owner's "Shared with · No one" row for an own iCloud file nobody else can open.
- The Leave section and its confirmation for that case: **Keep Only on This iPhone**, its footer and confirmation title/message; Show in Files in the confirmation only for a shared owner file.
- Settings › Shared access row: Shared / Joined / Not shared from iCloud's role and sharing state (1.0 shows Enabled / Disabled from the app's own storage mode only).
- Their strings in all 21 locales, the `sharedAccess.notShared` UI-test identifier, the not-shared UI test and screenshots.

Why it was removed: the status was read only when the screen appeared, and iCloud sets `ubiquitousItemIsShared` a few seconds after Invite People's share sheet closes. After inviting, the screen kept "Shared with · No one" and the Settings row changed between Not shared and Shared from visit to visit. Settings also mapped `role == .owner && !isShared` to Shared while the screen showed No one.

### Problem left open: a participant keeps using a file it lost access to

Steps: share a space on phone 1, join on phone 2 (updates arrive). On phone 1, stop sharing the file in Files. Phone 2 shows no error, and Settings › Shared access shows "Not set up" while the store still has the old file open. Only a relaunch shows the recovery screen ("shared file unavailable").

Causes:
- `recheckOpenSharedFile` runs on foreground and a few flows; nothing watches the open file while the app stays open.
- `SpaceFileInspector.linkedFileFacts()` returns nil when the saved link (bookmark) no longer resolves, and the Shared access screen reads nil as "not linked".

### Approach

- **Observe the open document.** `KeepDocument` (a `UIDocument`, so an `NSFilePresenter`) sets `observedPresentedItemUbiquityAttributes` (is shared, current user role, permissions) and handles `presentedItemDidChangeUbiquityAttributes(_:)`, `accommodatePresentedItemDeletion` and `presentedItemDidMove`. `AutomergeStoreImpl` forwards them as a publisher (StorageApi).
  - Sharing values changed → the Shared access screen and the Settings row reload (Shared / Joined / Not shared, Leave vs Keep Only on This iPhone). One mapping for both places.
  - File removed, moved, access lost or changed to View only → the existing lost path (close without saving, `availability = .unavailable`, recovery screen), the same as the foreground re-check. Guard against transient events.
- **A saved link that doesn't resolve isn't "not set up".** The inspector reports it as unreachable; the screen runs the re-check and the recovery screen takes over.
- **Fallback reloads without timers:** when the Invite People share sheet closes and when the app becomes active.

Device check first (the simulator can't share): which events iCloud sends, and how fast, when the owner shares or stops sharing and when a participant loses access. Log each event.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 The Shared access screen and the Settings row show the sharing status again (Shared with · No one, Keep Only on This iPhone, Settings Shared / Joined / Not shared), from one mapping
- [ ] #2 After Invite People creates a share, the screen and the Settings row switch from Not shared to Shared without leaving the screen, driven by the file's ubiquity-attribute changes; stopping sharing in Files switches them back
- [ ] #3 While the app is open, a participant whose access was removed (or who lost the file) gets the recovery screen within seconds, without a relaunch
- [ ] #4 Settings › Shared access never shows Not set up while a shared file is linked but unreachable; the recovery screen takes over
- [ ] #5 Unit tests with fake document events cover a sharing change, lost access, deletion and an unresolvable link
- [ ] #6 Checked on two devices: owner invites people and the screen updates; owner stops sharing in Files and the participant sees the recovery screen while the app is open
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
