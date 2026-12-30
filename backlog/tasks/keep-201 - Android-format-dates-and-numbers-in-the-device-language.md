---
id: KEEP-201
title: 'Android: format dates and numbers in the device language'
status: In Progress
assignee:
  - '@claude'
created_date: '2026-12-28T17:27:00Z'
updated_date: '2026-12-30T21:45:00Z'
labels:
  - android
  - skip
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-140
type: feature
project: android
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Goal: month names, dates and amounts follow the device (or per-app) language and region on Android.

Why: found in KEEP-140. Swift's Locale.current is en_001 on Android whatever the device language is, so translated screens show English month names and number formats. KEEP-140 fixed only the default currency, by reading the Java system locale (android/Sources/Keep/Startup/DeviceLocale.swift).

Also check: Calendar in the environment (\.calendar) is unavailable on Android, so first weekday and calendar may need the same treatment.

Related: KEEP-140 (PR #28), ios/doc/decisions/0084.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 On an emulator set to German, month names, dates and amounts on the Transactions screen use German formats; screenshot in the notes
- [ ] #2 A per-app language chosen in Android settings changes the date and number formats too
- [ ] #3 The first weekday follows the device region wherever a calendar is shown, or the gap is recorded with its fix
- [ ] #4 Unit tests cover how the locale is derived, and iOS formatting is unchanged
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
Root cause: Foundation on Android (6.4.2) hardcodes `Locale.current` to en_001 and offers no way to override it (no public reset in libFoundationEssentials). So the app has to hand the locale to each formatter.

1. CoreUtilities `AppLocale`: `Locale.app` and `Calendar.app`. Without an override they are `Locale.current` / `Calendar.current` (iOS, unchanged). Android sets the override from Java's app locale (`Locale.getDefault`, follows the per-app language) and system locale (region, first weekday). The derivation is a pure function with unit tests.
2. Shared formatting code reads `.app` (formatters, `.formatted`, DateFormatter/NumberFormatter, AppCalendar). Screens and factories don't change.
3. Android: set at `onInit`, refresh on resume; a change posts `NSLocale.currentLocaleDidChangeNotification`, which AppDateFormatter and AppCalendar already observe.
4. SwiftLint rule: no `Locale.current` / `Calendar.current`-based formatting in `shared/`.

Failure paths: Java can't be asked, or a tag is empty: log with `Logger.shared.error`, keep Foundation's locale (today's behavior). No app region in the tag: use the device's. No new UI.

Tests per AC:
- #1 emulator set to German, screenshot of Transactions.
- #2 per-app language set on the emulator, screenshot.
- #3 AppLocale unit tests (first weekday from device region); emulator check of the date picker.
- #4 AppLocaleTests on iOS and Android; existing formatter tests pass unchanged on iOS.
<!-- SECTION:PLAN:END -->
