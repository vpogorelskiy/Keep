---
id: KEEP-065
title: Voice recognition refinement
status: To Do
assignee: []
created_date: '2026-11-09T18:46:00Z'
updated_date: '2026-11-12T11:38:00Z'
labels:
  - voice
milestone: m-5
dependencies:
  - KEEP-015
project: ios
ordinal: 49000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Improve how a recognized transcript becomes transaction fields, mainly in the regex parser that every device without the language model depends on.

### Why

On an iPhone 15 Pro Max in Russian, "Купил продуктов на 5000" fills the amount but not the category "Продукты". The regex parser looks for the exact category name in the sentence, so a different word ending never matches.

The language model doesn't cover this. A check on macOS 27 shows `SystemLanguageModel` doesn't support 8 of the app's languages: Russian, Ukrainian, Polish, Czech, Slovak, Finnish, Hungarian and Romanian (`supportedLanguages` has da, de, en, es, fr, it, nb, nl, pt, sv among ours). Those languages, and every device without Apple Intelligence such as the iPhone SE 2, always use regex.

### Suggestions

1. **Match word forms (main change).** Treat two words as the same when they share a start of at least 4 letters and differ only in a short ending: "продуктов" = "продукты". Works in any language with no downloads. Apply it to category, account and tag names. The limits must reject pairs like "кафе" / "кафедра". Code: `VoiceTransactionParser.matchCategoryId`, `matchAccountIds`, `matchedTags`.
2. **Pick the best match, not the first.** `matchCategoryId` returns the first category that matches, using plain substring checks, so results depend on list order and a name can match inside a longer word. Compare whole words and prefer exact matches over word-form matches, and longer names over shorter ones.
3. **Add `NLTagger` word roots only if 1 misses too much.** It gave the right root for both Russian forms ("продукт"), but on the Mac only Russian and English had it, so it can't be the only method. Check `availableTagSchemes` at runtime.
4. **Measure spoken amounts.** The regex reads digits only, and "four fifty" could arrive as 4.50 or 450. Check what the recognizer really produces in a few languages before deciding whether number-word parsing is worth adding.
5. **Recognize simple dates in the regex parser.** "today" and "yesterday" are understood only by the language model. They could use per-language keyword lists, like the existing `voiceInput.keywords.*`.
6. **Check the language model on a device.** Try the prompt on an Apple Intelligence device in supported languages (spoken prices, several items, inflected names) and tune it.

Siri uses the same parser (`VoiceTransactionDraftCreator`), so 1, 2 and 5 change its drafts too.

### Optional: from the PR #37 review

None of these block anything. Pick up what's worth it while working here.

**Failure handling**
- A recognizer that ends on silence (1110) or its own cancel codes leaves the sheet on Listening with a dead recognizer, so later speech isn't heard. Restart recognition, or leave Listening. Needs confirming on a device (`SpeechRecognizerService.handle`).
- Log when accounts, categories, tags or the default account fail to load; the fallback to empty lists leaves no trace (`VoiceCaptureViewModel.loadContext`).
- Report a language model error separately in analytics, for example `regex_model_error`. Today it looks the same as an unsupported device (`FallbackVoiceInterpreter`, `AnalyticsVoiceParser`).
- Log a failed audio session deactivation (`SpeechRecognizerService.deactivateSession`).

**Tests**
- Replace the fixed 50 ms sleeps before negative assertions with a positive signal (`VoiceCaptureViewModelTests`).
- `FallbackVoiceInterpreter`: a model that ignores cancellation still times out promptly.
- `matchedTags`: Cyrillic and mixed-case tags, regex characters ("c++", "a.b"), an empty tag, a tag next to punctuation.
- More view model transitions: `appLeftForeground` from a failure state, `retry` from `.noSpeech` and while recording, `done` twice, `.failed(.audio)` after words, events arriving after `done`.
- Cover the voice outlines; `voiceHoldOutlines` exists for this.
- UI tests for transfer and date prefills, permission denied and microphone busy, which only have screenshots today.

**Type design**
- Make the switches in `VoiceCaptureSheet` exhaustive, so a new phase or reason can't silently get the Done button.
- Enforce "every id exists in the context": `VoiceLanguageModelInterpreting` returns `VoiceLanguageModelOutput` and `FallbackVoiceInterpreter` resolves it; narrow the public init and the `parser:` overload.
- Stop `voiceInputFinished` allowing meaningless pairs: `AnalyticsVoiceOutcome.sheet(parser:)`. Consider a parser kind that doesn't depend on Analytics.
- Replace `isVoiceEntry` and `voiceFilledFields` with one stored `prefillSource` (`AddTransactionSheetViewModel`).
- Make the "new instance per read" contract explicit: `makeSpeechRecognizer()` on the deps, or a scoped factory; type the errors of `SpeechRecognizing.start`.

**Accessibility**
- The status row has a fixed 20 pt height and clips at large Dynamic Type sizes; use `@ScaledMetric` or a minimum height (`VoiceCaptureSheet`).

### Links

ADR 0032 (voice capture and parsing), KEEP-015.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 With the regex parser, "Купил продуктов на 5000" selects the existing category "Продукты"
- [ ] #2 Inflected account and tag names match the same way; voice still never creates a tag
- [ ] #3 Unit tests cover word forms in Russian and at least one other inflected language, and rejected look-alikes such as "кафе" / "кафедра"
- [ ] #4 When several categories match, the result doesn't depend on their order, and an exact match beats a word-form match
- [ ] #5 Existing parser and Siri draft tests still pass
- [ ] #6 Spoken-amount results are recorded in the task, with a decision on number-word parsing
- [ ] #7 On a device with VoiceOver on, the "Voice Transaction" action on "+" opens the voice sheet
<!-- AC:END -->

## Definition of Done
<!-- DOD:BEGIN -->
- [ ] #1 Build green and unit tests of every touched package pass (n/a without code changes)
- [ ] #2 Screen changes: light/dark screenshots match Penpot and the UI suite passes (n/a otherwise)
- [ ] #3 Lint reports nothing on the changes (n/a without Swift changes)
- [ ] #4 Docs changed with the code: AGENTS.md, ARCHITECTURE/UI_STRUCTURE, ADR, docs/contracts, package README as relevant
<!-- DOD:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
2026-11-12, from the KEEP-028 device check (Siri, Russian): "перевод 2000 с Дебетовая Карта на Кредитная карта" kept only the first account. KEEP-028 fixes the typed-intent part (the shortcut's type now reaches the parser, so a transfer keeps its second account). Still for this task: (a) category matching by substring makes a category word inside an account name ("кредит" in "кредитная") decide the type and drop the transfer: suggestion 2 (whole words, best match); (b) Siri and speech recognition return inflected account names ("с дебетовой карты на кредитную карту"): suggestion 1 (word forms) for accounts, including the second one of a transfer; (c) from/to by prepositions (с/на, from/to) rather than by order of appearance.
<!-- SECTION:NOTES:END -->
