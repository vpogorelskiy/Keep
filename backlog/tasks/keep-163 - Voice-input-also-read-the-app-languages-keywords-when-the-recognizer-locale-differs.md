---
id: KEEP-163
title: >-
  Voice input: also read the app language's keywords when the recognizer locale
  differs
status: To Do
assignee: []
created_date: '2026-12-06T15:07:00Z'
labels:
  - voice
milestone: m-4
dependencies: []
priority: low
type: enhancement
project: ios
ordinal: 108000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
## Problem

`RegexVoiceInterpreter` passes the *speech recognition* locale to `VoiceTransactionParser`, which loads the type keywords (`voiceInput.keywords.expense|income|transfer|negativeAmount`) for that locale only. When the recognizer language differs from the app language, the app language's keywords are never read.

Found in KEEP-101 (Serbian Latin): iOS has no Serbian recognizer (`sr-RS` is in `VoiceRecognitionLanguage.all` but `SFSpeechRecognizer.supportedLocales()` doesn't report it on iPhone 15 Pro Max, iOS 27.2.1). A Serbian user has to choose Croatian (`hr-HR`) in the voice language list. The parser then reads the `hr` keywords (expense: rashod, plaćeno, kupovina; income: prihod, plaća, primljeno; transfer: prijenos, preneseno), not the `sr-Latn` ones. "Potrošio na namirnice 5000 dinara" parsed as an expense only because "namirnice" is an expense category. "Primio plata ..." or "prebaci ..." match none of the Croatian keywords. The same mismatch affects any pair, such as an English app with a German recognizer.

## Proposed fix

In `VoiceTransactionParser`, build each keyword list from the recognition locale **and** the app's UI language (`Bundle.main.preferredLocalizations.first`, or the language chosen in Settings), merged and de-duplicated, then match as today. The app language is resolved with the same script-aware bundle lookup added in KEEP-101 (`sr_Latn_RS` finds `sr-Latn.lproj`).

- Unit tests in `VoiceTransactionParserTests`: recognizer `hr-HR` with app language `sr-Latn` parses "primio 500" as income and "prebaci 100 ..." as a transfer; recognizer `de-DE` with app language `en` still parses the German keyword; same locale for both changes nothing.
- Check the risk of accidental matches from the second list (keywords that mean something else in the other language) by running the existing parser tests for every locale pair that shares a word.
- Decide where the app language comes from so tests can inject it (a parameter with a default).

Alternative (narrower): merge only when the app language is `sr-Latn` and the recognizer is `hr`. Safer for other languages, but special-case code.

## Links

KEEP-101 (Serbian localization, task notes: AC6 device check), KEEP-065 (voice parsing), `VoiceRecognitionLanguage`, `RegexVoiceInterpreter`, `VoiceTransactionParser`.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Parser reads the keywords of the recognition locale and of the app language, merged
- [ ] #2 Unit tests cover hr recognizer with sr-Latn app language (income, transfer, expense), de recognizer with en app language, and identical locales
- [ ] #3 No existing parser test changes its result
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
