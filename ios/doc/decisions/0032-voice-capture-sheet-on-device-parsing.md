# 0032. Voice capture: a recording sheet, on-device parsing with a regex fallback (2026-11-09)

Status: Accepted (2026-11-09)

**Decision:** Holding "+" opens a short voice sheet (`SheetDestination.voice`, built by `VoiceInputViewsFactory`) that records from the moment it appears. The status, transcript, level and failure states all live in that sheet, with Cancel and a primary button at the bottom and no toolbar. A finished capture sends `VoiceInputActions.openTransaction(prefill:)` and the sheet is replaced by the ordinary Add Transaction sheet, as a separate transition. `AddTransactionPrefill.source` carries which fields voice filled, for the outlines and the analytics entry method.

Speech-to-text is `SFSpeechRecognizer` (`SpeechRecognizing`), which works on every iOS 17+ device: on the device where the language supports it, otherwise on Apple's servers. The transcript becomes fields through `FallbackVoiceInterpreter`: Apple's Foundation Models when `SystemLanguageModel` is available **and** supports the recognition language; the regex parser otherwise, on errors and after 8s. Model answers pass through `VoiceLanguageModelOutput.resolved`, which maps names to ids and drops anything that doesn't exist, so voice never invents an account, category or tag.

"Didn't catch that" means nothing was heard. Recognition that can't run (no permission, recognizer unavailable or offline without on-device support, microphone busy) is a separate state with its own message.

**Why:** Cancel sits at the bottom because the thumb is already there after holding "+", and a short sheet has no use for a toolbar, an exception to "close at top-left on sheet roots". The separate transition keeps voice content out of `AddTransactionSheet`, which already carries too much with split mode (KEEP-062 refactored it; voice stays a sheet of its own).

**Rejected alternatives:**
- An overlay above the tab bar driven by the held finger (release to finish, slide to cancel or lock): built first and tried on devices; holding while speaking was inconvenient.
- A close button at the top in addition to Cancel: two controls for the same thing, further from the thumb.
- Stopping automatically on silence: cuts off people who pause mid-sentence. May be tried later.
- Morphing the voice sheet into the form now: see KEEP-062.
- On-device speech recognition only: voice input would stop working for languages without an on-device model.
- Summing every number in the regex fallback for "two items in one sentence": it can't tell a second price from a card number or a date, so the regex takes the first amount and only the language model adds items up.
- Sending transcripts to a cloud model: the app's data stays with the user.

**Consequence:** `VoiceTransactionDraftCreator` and the regex parser stay for Siri, which still saves drafts. Tests and screenshots replace the recognizer with `ScriptedSpeechRecognizer` through `AppLaunchArguments.voiceTranscript`; `@Generable` needs iOS 26, so everything touching FoundationModels is behind `canImport` and `@available`.
