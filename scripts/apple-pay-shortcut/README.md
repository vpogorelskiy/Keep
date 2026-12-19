# Apple Pay shortcut links (KEEP-103, ADR 0046)

Settings › Apple Pay › Add the shortcut opens an iCloud link that installs "Keep Apple Pay": a shortcut
whose Wallet transaction trigger (any card) runs `LogWalletPaymentIntent` with Wallet's Amount, Merchant
and Card or Pass as text. Its automation arrives off; the user turns it on.

The action names the app's bundle ID, so each build has its own link, read from the build setting
`KEEP_APPLE_PAY_SHORTCUT_URL` (Info.plist `KeepApplePayShortcutURL`). A build without one shows Add
disabled.

## Make the links

1. On a Mac signed in to iCloud: `python3 -I scripts/apple-pay-shortcut/make_shortcuts.py`. It writes
   `out/Keep Apple Pay (Dev).shortcut`, `… (Beta).shortcut` and `Keep Apple Pay.shortcut` (git-ignored),
   each checked (one action, this build's intent, the three bindings, the Wallet trigger) and signed with
   `shortcuts sign --mode anyone`.
2. On an iPhone: AirDrop a file, add the shortcut, then in Shortcuts › the shortcut › Share › Copy iCloud
   Link. A build that isn't installed works too (KEEP-027), so the release link can be made before release.
3. Put each link into `KEEP_APPLE_PAY_SHORTCUT_URL` of its configuration (Debug = dev, Beta, Release).

## When to make new links

- The intent's type name or a parameter key changes: never do that, it breaks every installed shortcut.
  Add a new optional parameter instead, update the template and make new links (old links keep working).
- The team ID changes.

`template.plist` comes from the dev shortcut authored on an iPhone in KEEP-027 (the link's public
record, `https://www.icloud.com/shortcuts/api/records/<id>`, field `shortcut`), with the bundle ID
replaced by `__BUNDLE_ID__`.
