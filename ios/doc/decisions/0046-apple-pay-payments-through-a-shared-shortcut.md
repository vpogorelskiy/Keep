# 0046. Apple Pay payments reach the app through a shared shortcut with a Wallet automation (2026-11-29, KEEP-103)

Status: Accepted.

**Decision:**
- On iOS 27+, Settings › Transactions › Apple Pay installs **one iCloud shortcut link** per build (dev,
  beta, release). The shortcut's trigger is Wallet's transaction trigger (any card); its only action is
  the app's `LogWalletPaymentIntent`, with Wallet's Amount, Merchant and Card or Pass bound as **text**
  (`amountText`, `merchant`, `card`). The automation comes with the shortcut and arrives off; the app
  can't create or read automations, so the screen opens the link and the Shortcuts Automation page, and
  ticks those two steps when their buttons are tapped.
- The user must **run the shortcut by hand once** ("Run the shortcut manually"): Shortcuts asks for permission to
  run the app's actions only on a manual run, and a payment before that is lost (KEEP-027; whether
  this holds for every shortcut is KEEP-107). The manual run has no values; the intent records it as the
  setup check and answers nothing. Any run with no values is skipped silently.
- A payment becomes a **local draft** (ADR 0037), never a transaction: account from the card's mapping
  (card name → account, device-only like ADR 0029) or the default account; amount parsed from text
  (`WalletAmountParser`) and converted into the account's currency at the app's rates, left empty when a
  rate is missing (never 1:1); the note keeps what Wallet sent ("Apple Pay: <card>, <amount>, <merchant>").
  The description stays empty, because the transaction form takes a description as a favorite's name.
  A draft is always saved, with what couldn't be read left for the user; Keep's notification says what
  to finish.
- The intent always returns `.result()` (no dialog): a dialog would show as a Shortcuts banner next to
  Keep's own notification, and an intent has one result type, so the setup run can't answer differently
  from payments. It throws only when the draft can't be stored, so Shortcuts shows the message.
- **The intent's type name and parameter keys are bound by every published link and must never be
  renamed.** Links are made per build from one template (`scripts/apple-pay-shortcut/`): the shortcut's
  action names the app's bundle ID.

**Why:**
- It's the only way for a third-party app to see in-store Apple Pay payments without a server, a bank
  connection or an Apple partnership, and it needs no account (product principles). Another expense
  tracker on the market ships the same shape; KEEP-027 proved it end to end on iOS 27.
- Drafts keep the user in control of what enters the shared space: Wallet's values (store codes in
  merchant names, issuer product names for cards) need review.
- Text parameters: a numeric `IntentCurrencyAmount` bound to Wallet's Amount was nil on every payment
  and carried the link author's currency (KEEP-027).

**Rejected alternatives:**
- *FinanceKit:* a managed entitlement for organizations only, and it covers Apple Card and a few UK
  banks, not the cards people pay with.
- *App Shortcuts (`AppShortcutsProvider`):* they can't bind the output of Wallet's trigger, so the user
  would build the automation by hand.
- *An account parameter in the intent:* two places to choose an account (the shortcut and the card
  mapping); the mapping is the one place.
- *A numeric amount parameter:* see Why.
- *A dialog for the setup run, or opening the app after it (`.result(opensIntent:)`):* the user chose a
  silent run; the Apple Pay screen shows the tick when they come back (2026-11-29).
- *Guided manual setup below iOS 27:* 20-locale step-by-step instructions for a shrinking group. The
  intent stays visible in Shortcuts on iOS 17–26, so a hand-built automation works there, unadvertised.
- *Saving payments as transactions:* unreviewed Wallet data would sync to the whole space.

**Consequence:**
- New fields on a payment need a new optional intent parameter and a new link version; old links keep
  working without it.
- KEEP-104 learns the category from the draft's `walletMerchant`, which stays even if the note is
  edited.
