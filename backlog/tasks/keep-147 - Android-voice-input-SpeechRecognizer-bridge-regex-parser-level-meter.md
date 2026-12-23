---
id: KEEP-147
title: 'Android voice input: SpeechRecognizer bridge, regex parser, level meter'
status: To Do
assignee: []
created_date: '2026-12-01T12:28:00Z'
updated_date: '2026-12-23T09:56:00Z'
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
- [ ] #1 On Android, speaking a phrase in a supported language creates a draft with the amount, category and note the shared parser extracts; parser unit tests run on Android
- [ ] #2 Permission denied, no recognizer and nothing recognized each show a defined state and are logged and tracked
- [ ] #3 A level meter replaces the iOS waveform; screenshots are in the notes
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot; UI tests compile and the affected ones pass (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->
