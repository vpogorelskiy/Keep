---
id: KEEP-148
title: 'Android analytics: Firebase behind AnalyticsService, with the consent screen'
status: To Do
assignee: []
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-25T16:13:00Z'
labels:
  - android
  - skip
  - analytics
  - privacy
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-146
references:
  - >-
    backlog/tasks/keep-114 -
    Ask-for-analytics-consent-on-first-launch-Share-Not-now-and-add-a-Settings-toggle.md
  - https://skip.dev/docs/modules/skip-firebase/
type: feature
project: android
ordinal: 25000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
The same analytics events as iOS (`docs/contracts/` analytics events) are sent from Android, only after consent, through the existing `AnalyticsService` seam.

### Scope
- **SDK:** the Firebase iOS SDK doesn't build for Android. Use SkipFirebase (SkipFirebaseAnalytics) or the Firebase Kotlin SDK behind `AnalyticsService`, registered from Integration. Add a separate Android app in the Firebase project (`google-services.json`, kept out of git if it holds anything secret; decide in the plan).
- **Consent:** the first-launch consent and Settings toggle from KEEP-114 work on Android. Analytics collection is off until the user agrees, exactly as on iOS.
- **Events:** the analytics event contract holds on Android; a platform property tells the two apps apart.
- **Privacy:** the Play Console Data safety form gets the collected data. Write the answers in the notes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Android sends the contract's events through AnalyticsService only after consent; with consent off nothing is sent (checked in Firebase DebugView)
- [ ] #2 The consent screen and Settings toggle from KEEP-114 work on Android
- [ ] #3 The analytics event contract in docs/contracts/ mentions the platform property; the Data safety answers are in the notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Also depends on KEEP-114 (analytics consent). It has no task file in the repo, so it is not listed as a dependency.
<!-- SECTION:NOTES:END -->
