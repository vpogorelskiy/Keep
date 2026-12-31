# 0089. Android voice input runs the shared sheet over Android's SpeechRecognizer (2026-12-31)

Status: Accepted (KEEP-147). Extends 0032 (voice sheet) and 0081 (seams).

**Decision:**
- **One sheet, one parser.** VoiceInput is in `shared/`: the sheet, its states and the regex parser are the same code on
  both platforms. `SpeechRecognizing` and `VoiceLevelMeter` are in VoiceInputApi; Apple's Speech, AVFoundation and
  UserNotifications code is in Integration's `Platform/`. Foundation Models stays iOS only.
- **`android/Sources/SpeechInput`** holds Android's `SpeechRecognizing`: plain Swift over a small protocol, `SpeechService`,
  with unit tests. The Kotlin part in the app (`SpeechBridge`) only passes calls and callbacks on.
- **Sessions are joined.** Android ends a session at every pause. The recorder starts the next one at once and joins the
  texts, so the recording ends when the user says so, or after 60 seconds, as on iOS (0032 rejects stopping on silence).
  Events of a session that is over are ignored.
- **The on-device engine first** (Android 12+), the phone's speech service when there is none or when it doesn't have the
  language or doesn't answer within five seconds: Android doesn't report an engine it can't connect to, such as a disabled
  one. That service may send speech to its servers, as Apple's does for some languages.
- **Every curated language is offered.** Android tells an engine's languages only from version 13 on, and not reliably. A
  language the phone can't recognize ends in "Can't recognize speech".
- **The microphone is the only permission.** Android doesn't say whether a missing permission was refused, so the app asks
  every time; after a second refusal Android answers without a prompt, and the sheet offers the settings. Nothing asks for
  notifications: they announce Siri drafts, which Android doesn't have.
- **One level bar** shows the loudness the recognizer reports, instead of the waveform. iOS shows the same bar with
  Reduce Motion.
- **Errors** become the sheet's states: no engine, no language and no network are "Can't recognize speech"; a microphone in
  use is the microphone state. An engine that ends 30 sessions in a row without a word is "Can't recognize speech"
  too. Each is logged and tracked as an error, also when it shows only after Done. Once words were heard, they go on to the form and the failure is only
  logged. A refused permission, and Done with nothing heard, are tracked as outcomes.

**Rejected alternatives:**
- *Stopping at the first pause*, Android's usual behavior: cuts off people who pause in a sentence.
- *Android 13's segmented session* (`EXTRA_SEGMENTED_SESSION`): services support it differently, and Android 9 to 12 would
  need the joining anyway.
- *Recording the audio ourselves and passing it on* (`EXTRA_AUDIO_SOURCE`): Android 13+ only.
- *An own speech model in the app:* tens of megabytes per language.
- *The waveform in a Compose canvas:* a second drawing to keep in step, for decoration.
- *Offering only the languages the engine names:* missing before Android 13, and incomplete lists would hide languages
  that work.

**Consequence:**
- The recorder can miss a word spoken in the moment between two sessions, and some phones play a sound at each start.
- The Kotlin class can't be unit-tested (`skip android test` starts no JVM); it is checked on a device.
- A phone without a speech service, such as one without Google's apps, has no voice input and says so.
