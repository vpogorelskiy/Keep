---
id: KEEP-147
title: 'Android voice input: SpeechRecognizer bridge, regex parser, level meter'
status: In Review
assignee:
  - '@claude'
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-31T03:47:00Z'
labels:
  - android
  - skip
  - voice
  - skip-branch
milestone: m-8
dependencies:
  - KEEP-144
references:
  - https://developer.android.com/reference/android/speech/SpeechRecognizer
type: feature
project: android
ordinal: 24000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Part of the Android (Skip) plan, phase 3. **Base branch:** `skip` (label `skip-branch`).

### Goal
Voice entry on Android: speak a transaction, get a draft filled by the shared regex parser.

### Scope
- **Recognizer:** a `SpeechRecognizing` seam already sits in front of `SFSpeechRecognizer` + AVAudioEngine (or add one). Its Android implementation uses `android.speech.SpeechRecognizer` (on-device where available) with the `RECORD_AUDIO` permission flow. The voice-language setting maps to the recognizer locale.
- **Parsing:** the shared regex parser only. Foundation Models parsing is iOS-only. Gemini Nano on supported devices is a later idea; leave a draft if it looks worthwhile.
- **Waveform:** the SwiftUI `Canvas` isn't supported. Use a simple level meter from the recognizer's RMS callbacks (Compose drawing through `ComposeView`, or plain shapes).
- **Errors:** no recognizer service, permission denied, offline, nothing recognized. Show the same states as iOS where they exist, and log and track each.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 On Android, speaking a phrase in a supported language creates a draft with the amount, category and note the shared parser extracts; parser unit tests run on Android
- [x] #2 Permission denied, no recognizer and nothing recognized each show a defined state and are logged and tracked
- [x] #3 A level meter replaces the iOS waveform; screenshots are in the notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [x] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [x] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [x] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [x] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
**Design in short:** the VoiceInput package moves to `shared/`; Apple's speech and notification code moves behind it into Integration (ADR 0081); Android gets its own recognizer. The sheet, its states and the regex parser are the same code on both platforms.

1. **Move** `ios/Packages/Features/VoiceInput` to `shared/Features/VoiceInput` (commit that only moves, with the paths that name it).
2. **Seam:** `SpeechRecognizing`, its events and `VoiceLevelMeter` go to `VoiceInputApi`. `SpeechRecognizerService` and `UserNotificationDraftNotifier` go to Integration's `Platform/`; the supported speech languages reach the picker and the stored-language lookup from the platform. `resolve(stored:)` takes the device's locale from the caller: `Locale.current` is `en_001` on Android.
3. **Android build of VoiceInput:** skip.yml, KEEP_ANDROID block, umbrella. Keyword lists are looked up by bundle URL, which also works in an APK. The sheet uses CoreUI's compatibility helpers; the waveform's Canvas becomes one level bar on Android (the look iOS has with Reduce Motion).
4. **Recognizer:** `android/Sources/SpeechInput` (Swift, tested): `AndroidSpeechRecognizer` over a `SpeechService` protocol. In the app: the Kotlin bridge to `android.speech.SpeechRecognizer`, the RECORD_AUDIO request, manifest permission and `<queries>`.
   - On-device recognition when the phone has it, else (or when it lacks the language) the phone's speech service.
   - Android ends a session at every pause. The recognizer starts the next one and joins the texts, so recording lasts until Done or 60 s, as on iOS (ADR 0032 rejects stopping on silence).
5. **App:** hold + opens the sheet, tap still opens Add Transaction; a result opens the prefilled form. Files of its own, `MainTabView` changes stay small (KEEP-146 edits it too).
6. **Docs and CI:** ADR for the recognizer, ADR 0081 update, android README/AGENTS, ARCHITECTURE, UI_STRUCTURE, design/android.md; VoiceInput's tests join the Android CI run.

**Failure paths** (the states exist in the iOS sheet; no new error UI)

| What fails | User sees | Logged / tracked |
|---|---|---|
| Microphone denied (once or for good) | Voice input needs access, Open Settings; Android's text names only the microphone | warning, `voice_input_finished` unavailable |
| No speech service on the phone; language not supported | Can't recognize speech right now, Try again | error, outcome unavailable + `trackError` (SpeechFailure) |
| Offline (network, server errors) with nothing heard | same state (its text says to check the connection) | same |
| Microphone taken by another app, recognizer busy | Can't use the microphone, Try again | same |
| Any of these after words were heard | the words go on to the form | error logged by the recognizer |
| Nothing recognized | Didn't catch that, Try again | info, outcome no_speech |
| Recognizer ends every session at once | Can't recognize speech, after a bounded number of restarts | as above |
| No final result after Done | the last partial text is used after a time limit | info |
| Sheet closed, app in background, prompt still open | nothing keeps listening | outcome cancelled when recording |
| Accounts, categories or tags can't be read | form opens with less filled in | error |

**Tests per AC**
- #1: `VoiceTransactionParserTests` and the rest of VoiceInputTests on Android (emulator and CI); `AndroidSpeechRecognizerTests` with a fake service: joining sessions, partial and final texts, finish, cancel, late callbacks; emulator: a phrase to a filled form through the scripted or a real recognizer. A spoken phrase needs a real phone.
- #2: `AndroidSpeechRecognizerTests` for every error, on-device fallback, restart limit, permission; `VoiceCaptureViewModelTests` for state, log and tracking; emulator screenshots of denied, no recognizer, nothing recognized.
- #3: `VoiceLevelMeterTests` for decibels; light and dark screenshots in the notes.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
**Decisions** (rejected alternatives in ADR 0089):
- One level bar instead of a waveform in a Compose canvas: iOS already shows it with Reduce Motion.
- Android's sessions are restarted at each pause and joined; stopping on silence is rejected in ADR 0032, segmented sessions need Android 13.
- The microphone is the only permission, with its own text (`voiceInput.unavailable.permission.message.microphone`, 21 languages); the shared text also names Speech Recognition, which Android doesn't have.
- Voice input doesn't ask to show notifications on Android: they announce Siri drafts. `SilentDraftNotifier` stands in.
- `SpeechRecognizing` and `VoiceLevelMeter` are in VoiceInputApi, so `android/Sources/SpeechInput` doesn't depend on the feature.
- The recorder is a module of its own, not code in the app, because only modules below the app have unit tests.
- ADR number 0089: 0088 is taken on KEEP-146's branch.

**Checked on the emulator** (Android 14, 2026-12-31). Screenshots, left to right listening, nothing heard, no microphone permission, can't recognize: `backlog/docs/keep-147/voice-light.png` and `voice-dark.png`; the filled form: `voice-result-dark.png`.
- The emulator hears no audio (sound sent into its virtual microphone arrived as silence), so **no real speech was recognized**. Google's on-device engine did start, restarted at each pause and ended in "Didn't catch that".
- The path from Android's `SpeechRecognizer` to the form was run with a small stand-in speech service, installed on the emulator only and not in the repo. "Groceries at the market", a pause and "12.50 cash" opened Add Transaction with 12.50, Groceries, Cash and the note; "received 100" opened it as income. The level bar moved.
- Permission refused, refused for good, nothing heard, language unavailable, microphone error and no speech service each showed their state, a log line and an analytics event; the recognizer's failures are also tracked as errors.
- Two defects found and fixed there: Open Settings crashed the app (SkipUI's `openURL` can't open the settings, `UIApplication.open` can), and a disabled on-device engine left the sheet listening, because Android reports nothing (now a 5 second limit, then the phone's speech service).
- The parser didn't find its keyword tables on Android when it looked for the language's folder; it now asks for `Localizable.strings` of the language. The tests' Android build doesn't compile string catalogs, so `CompiledCatalog` writes the tables in the tests.

**A real phone still has to confirm:** real speech in a few languages; the bar's range with a real microphone; words lost or sounds played when a session restarts at a pause; the change to the speech service for a language the on-device engine lacks; being offline.

**DoD 2:** light and dark screenshots are there, but they weren't compared with Penpot: the Keep file wasn't open, and there are no Android boards for voice input listed in `design/android.md`. The sheet is the iOS sheet's own code and tokens. The UI tests compile; the suites are left to the nightly, on the user's instruction.

**Follow-ups:** the Voice language row in Android's Settings (KEEP-146's screens; the picker is ready in `voiceInputViewsFactory`); an Android version of the privacy policy, which names only iPhone and Apple's speech recognition, before the Play release; the "Hold + to speak" tip on Android.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Holding + on Android opens the same voice sheet as on iOS and fills in Add Transaction through the shared regex parser.

- VoiceInput moved to `shared/`. Apple's speech and notification code sits behind protocols, implemented in Integration.
- `android/Sources/SpeechInput` turns Android's short sessions into one recording: on-device engine first, the phone's speech service otherwise. The app has the Kotlin bridge, the microphone permission and the + button with a tap and a hold.
- One level bar replaces the waveform. Recognizer failures are logged and tracked on both platforms.
- ADR 0089; lint knows the new module; CI runs VoiceInput's tests on Android.

Verified: iOS build, lint and 3148 unit tests; Android app build, 144 VoiceInput tests and 118 tests in `android/`; every state on an emulator with a stand-in speech service. Real speech on a phone is still to be confirmed (see the notes).
<!-- SECTION:FINAL_SUMMARY:END -->
