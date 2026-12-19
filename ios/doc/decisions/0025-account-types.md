# 0025. Account types: eight types, retired values read as their replacement (2026-11-06, Calm Native B6)

Status: Accepted

**Decision:** `AccountType` has eight cases: `cash`, `bankAccount`, `savings`, `eWallet`, `creditCard`,
`loan`, `investment`, `other`. The user picks one in the Account Type picker of the account form; it
sets the account's default icon (`AccountType.iconId`, in AccountsApi since KEEP-077) and its group on the Accounts tab (Cash &
Bank, Savings & Investments, Credit, Other). `debitCard` is retired: stored values are read with
`AccountType.init(storedValue:)`, which maps `debitCard` to `bankAccount` and any unknown value to
`other`. `Codable` decoding goes through the same initializer, so a document written by another app
version never fails to load because of an account's type. The raw values are part of the sync file
contract (`docs/contracts/sync-document.md`).

**Why:** The form had no way to pick a type, and the old list didn't match how people keep money:
Debit Card duplicated Bank Account (it spends the same money), and there was no Savings or e-wallet
type (other expense trackers on the market separate savings and support PayPal-style
wallets). Throwing on an unknown raw value would drop the whole account from the synced document.

**Rejected alternatives:**
- Keeping Debit Card: two types for one pot of money invites tracking it twice.
- A separate Asset type for property and vehicles: "Other" covers it until there is a need to track
  them apart.
- Rewriting stored `debitCard` values in a migration: reading them as `bankAccount` is enough, and the
  next save writes the new value.
- Failing on unknown types: one newer client would make accounts disappear on older ones.

**Consequence:** Adding a type later is a contract change: older readers show it as Other. Retiring a
type needs a mapping in `init(storedValue:)`.
