# 0036. Siri: a two-turn voice entry, saved as a draft first, answered within a short budget (2026-11-11)

Status: Accepted (2026-11-11)

**Decision:** Siri adds a transaction through App Shortcuts (App Intents) in two turns. The user says a
localized phrase with the app name ("Keep, расход", "Add expense in Keep"); Siri asks what to record
and the user says the transaction. The question is asked from `perform()` (`SiriVoicePrompts`): a short
one for the shortcut's type ("Какой расход?"), with a type-specific example only for the first 3 Siri
entries across all shortcuts, because a long prompt on every run gets in the way. A general
`LogTransactionVoiceIntent` takes the type from the text; the typed intents (expense, income, transfer)
pass their type into the interpretation (`VoiceInterpretationContext.expectedType`), where it wins over
keywords and a matched category, so a transfer keeps its second account. There is no exchange shortcut:
an exchange is a transfer between accounts in different currencies. Phrases live in `AppShortcuts.xcstrings` with a phrase set per app locale;
`INAlternativeAppNames` adds the Russian spelling "Кип" (Russian only, for now). The first Russian spellings of the old app name were guesses; check how Siri hears "Keep" on a device before release.

The text is understood like in the voice sheet (`FallbackVoiceInterpreter`, ADR 0032), with a typed
shortcut's type as a fixed input, by `VoiceTransactionDraftCreator`, and kept as a **local draft**
(ADR 0037). The intent (`SiriVoiceEntryRunner`):

1. Checks Premium (≤1 s). A confirmed "no" gets a Premium answer and nothing is kept. Nothing said
   gets a "not saved" answer.
2. Saves a bare draft right away (`SiriVoiceRequest.bareDraft`): the note "Siri: <what was said>" and
   the request needed to interpret it (`TransactionDraft.pendingInterpretation`). The draft is the
   queue: it survives the app being suspended, and its id is the final draft's id.
3. Fills it in (`SiriVoiceEntryProcessor`: waits for the premium status, interprets, saves the
   completed draft, notifies) inside a `UIApplication` background task, racing an answer budget of
   2.5 s (`SiriVoiceEntryRunner.standardAnswerBudget`). Nothing waits for the budget file: accounts and
   categories come from SwiftData as of the last launch.
4. In time, Siri reads the draft back ("Draft saved: $20.00 · Groceries · Card") or the specific failure
   (no account, saving failed). Otherwise Siri answers with a fixed "accepted" phrase, worded by whether a
   notification will follow, and the work goes on in the background.
5. Drafts still waiting for interpretation (the app was suspended, Premium unknown) are filled in by
   `AppLaunchTasks` at the next launch and whenever the app becomes active, one pass at a time.

A draft that is filled in posts a notification with its summary; one that is dropped (no Premium after a
re-check, no account, interpretation kept failing) posts why, with the spoken text. A confirmed
"no Premium" before anything is saved, and a draft still waiting, post nothing; Siri's answer is the
feedback. Tapping a draft notification opens the draft in the transaction form (`DraftNotificationRouter`
→ `MainTabView` → `TransactionFormDestination.editDraft`). The notification delegate is set in
`KeepApp.init`, the one launch step outside `AppLaunchTasks.run()`: it must be set before launch
finishes, or the tap that launched the app is lost.

Notification permission: the app asks for **provisional** authorization at launch (no prompt; delivered
quietly to Notification Center), and for full authorization after the first in-app voice capture that
opens the Add Transaction sheet (the system shows the prompt once). A Siri run never prompts; without permission the draft is still saved and Siri still answers.

**Why:** An App Shortcut phrase can only hold `AppEntity`/`AppEnum` parameters, never free text, so
"Keep, spent 2000 on groceries" can't be one sentence with public APIs. Siri gives an intent a limited,
undocumented time (about 10 s is reported) and then answers with a generic error; when Siri launches
the app, the premium check and the language model can together take longer. Saving the bare draft first
means a slow or suspended run never loses what was said, and the short budget keeps the read-back in the
common case. Premium is checked before saving so a free user hears an honest answer
instead of "accepted". Provisional authorization confirms Siri drafts from day one without an unexpected
prompt; the full prompt comes when the user has just used voice input and the request makes sense.

**Rejected alternatives:**
- One-sentence capture through SiriKit custom intents (`INSendPaymentIntent` or an `.intentdefinition`):
  deprecated, the payment domain doesn't fit, and custom intents have the same free-text limit.
- `openAppWhenRun` into the voice sheet: one Siri turn fewer, but the app comes to the foreground and
  nothing is saved in the background.
- Apple Intelligence assistant schemas: no finance domain, and no Russian.
- Always answering with a fixed phrase right away: no read-back of what was understood, and silent when notifications are provisional or off.
- Waiting for everything before answering: Siri's time limit turns a slow launch into a generic error and
  a lost entry.
- Asking for notification permission during the first Siri run, or only through a Settings toggle.
- A fixed `requestValueDialog` with an example: the same long prompt on every run, whatever the shortcut.
- A separate exchange shortcut: one more phrase set for what the transfer shortcut already covers.
- Localized `INAlternativeAppNames` per locale: alternative names aren't language-specific, so the base
  `Info.plist` carries them.
- A separate pending queue (a JSON file in Application Support) in front of drafts saved to the shared
  document (the first version of this decision): the run had to wait for the budget file to open, which
  was slow from iCloud and needed a race against hydration, and a corrupt queue file could lose entries.
  Local drafts (ADR 0037) made the draft itself the queue.

**Consequence:** Siri can't be UI-tested; the runner, processor and request are unit-tested with stubs and
Siri is checked on a device. Phrase changes reach Siri only after the app is installed or updated. The
Monetization `start()` now makes later calls wait for the first entitlement check, which the Siri
readiness relies on.

**Update (2026-11-16, KEEP-077):** `DraftNotificationRouter` also handles recurring reminders (ADR 0041).
A tap on a draft notification now switches to the Transactions tab and opens the draft's form there,
replacing any open sheet; a tap that launched the app is held until the tab view is on screen
(`NotificationTapNavigator`, KEEP-088 item 1). Turning on "Remind me on the due day" for a recurring rule
is a second place that asks for full notification permission. The permission helper
(`NotificationAuthorizing`) moved to CoreUtilities.
