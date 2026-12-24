# 0062. Contextual tips use TipKit behind a SwiftUI hook; features report actions through `FeatureTipEventReporting` (2026-12-08, KEEP-084)

Status: Accepted. Updated 2026-12-23 (KEEP-193): the TipKit code moved from `HelpApi` to `Help`.

**Decision:**
- **TipKit** draws the app's contextual tips: one-time popovers anchored on the real control, shown when
  their rules match and invalidated for good once the user does what the tip teaches. At most one new tip
  a day (`Tips.configure([.displayFrequency(.daily)])`). The first two: **Hold + to speak** on the tab bar
  + and **Split a receipt** on the Add Transaction split button.
- Tips are **stage 1 of 3** of the in-app guidance (2026-12-08): tips at the entry points of the least
  obvious features (KEEP-084), a few intro pages on first launch before the analytics question (KEEP-167,
  in `IntroGuide`), and Help in Settings with a full guide per feature (KEEP-166). Tips don't replace either.
- **Where the code lives:** a feature module pair `Help` + `HelpApi`.
  - `HelpApi` is shared code (ADR 0081): it must build for Android, so it imports no TipKit. It holds
    `FeatureTipID`, the tips' strings, the reporting seam (`FeatureTipEvent` plus the
    `FeatureTipEventReporting` protocol) and the anchor hook: a view anchors a tip with
    `.featureTip(.holdToSpeak, arrowEdge:)`, which hands the view to the `FeatureTipAnchoring` in the
    SwiftUI environment (`\.featureTipAnchoring`). The environment always has one: without it, a stand-in
    draws no tip, so the view stays as it is. That is Android's and previews' normal state; on Apple it
    means the root forgot the hook, and it logs an error.
  - `Help` holds everything that uses TipKit: the tip types (`HoldToSpeakTip`, `SplitReceiptTip`),
    `FeatureTipID.tip` (the one place that maps an id to its tip type), the TipKit events the rules count
    (`FeatureTipRuleEvents`) and `TipKitFeatureTipAnchoring`, which draws the popovers. Integration's
    `KeepRootView` puts it into the environment (`Container.featureTipAnchoring`), next to the platform
    presenters (ADR 0082) and above every sheet, so it reaches the Add Transaction sheet too.
  - `Help` also holds `FeatureTipsController`: it configures TipKit from `AppLaunchTasks.runBeforeFirstFrame()`
    (before any view that anchors a tip appears) and turns each reported `FeatureTipEvent` into TipKit calls
    (donate `transactionSaved`; invalidate a tip once its action happened). TipKit sits behind a small
    `TipKitClient` protocol that only passes calls through, so the mapping is unit-tested without TipKit's
    app-wide datastore.
  - Features report actions with `FeatureTipEventReporting.report(_:)`, which they get through their Deps
    (Integration supplies `Container.featureTipEvents`). They never call TipKit's donate or invalidate
    directly. Today: the Add Transaction sheet reports a new transaction (not an edit) and a saved split;
    AppUI reports voice input opened, where holding + presents the voice sheet. KEEP-166 adds Help's
    screens to the same package: tip strings stay in `HelpApi`, screen strings go in `Help`.
- **Naming:** in code, "tip" alone already means a donation (Monetization, ADR 0045:
  `KeepTipProductPrefix`). The guidance types carry a `Feature` prefix (`FeatureTipID`,
  `FeatureTipsController`) and say "report", not TipKit's "donate", so neither reads as the tip jar.
- **Rules count only what they need.** "Shown after N saves" is a TipKit event (`transactionSaved`) with a
  donation-count rule; "gone once done" is an invalidation (`.actionPerformed`), not an event.
- **Tests:** UI-test launches (`--uitesting`) hide every tip (`Tips.hideAllTipsForTesting()`);
  `--ui-show-tips all|<ids>` shows tips regardless of their rules for screenshots; `--reset-storage` also
  resets TipKit's datastore. All three run before `Tips.configure`, as TipKit requires. CoreUI's
  `UITestLaunchConfigurator` reads the arguments, as for the other UI-test switches; `Container+Help`
  hands them to `FeatureTipsLaunchOptions`.
- **Developer preview:** Settings › Developer › Preview Tips (Debug and Beta builds) shows the tips again
  at their next trigger: "Split a receipt" the next time Add Transaction opens, "Hold + to speak" after the
  next new transaction. A preview is the same tip under a fresh TipKit id (`FeatureTipPreviews` in
  `Help`, started by `FeatureTipsController`), without rules and ignoring the daily limit; the anchors
  observe the previews, so one replaces the tip on screen. Previews last until the app quits. Rejected:
  `Tips.resetDatastore()` and the testing overrides (only take effect before `Tips.configure`, so they
  need a relaunch); `Tip.resetEligibility()` (iOS 26+, and the rules and the daily limit would still apply).
- **Privacy:** TipKit keeps its datastore in the app's container on the device; nothing is sent.

**Why:** Voice input (a long press on +) and Split (inside the add form) are main features new users
don't find on their own. A tip at the control, when it's relevant, teaches without a tour that breaks with
every redesign. TipKit gives that with system styling, rules, display frequency and persistence for free.

**Rejected alternatives:**
- **A custom popover or coach mark:** reimplements what TipKit does (anchoring, arrow placement, rules,
  frequency, persistence) and wouldn't look like the system.
- **Tip types in CoreUI:** every feature depends on CoreUI, so TipKit and the tips' strings would sit
  under all of them; tips are one feature's concern.
- **Each tip in the feature that anchors it:** the tips' rules count actions from other modules (saves in
  Transactions, opening voice and the + in AppUI); events and invalidations need one shared
  place every one of them can import.
- **Features call TipKit directly:** no seam to test what a feature reports, and TipKit's global state
  would leak into feature unit tests.
- **Anchors attach `.popoverTip(SomeTip())` themselves:** each feature would import TipKit and the tip
  types, and the id → type map would repeat at every anchor. `.featureTip` hides TipKit's anchoring
  options too; add a parameter (or a `TipView` variant) when a tip needs one.
- **The anchoring through `AppUIDeps`, set by AppUI's root** (KEEP-193): one more member of the shell's contract
  for something the shell never calls, and a second pattern next to `platformPresenters`.
- **A first-launch slide deck instead of tips:** short intro pages come separately (KEEP-167); they
  explain once, while a tip appears at the moment the control matters.

**Consequence:** A new tip is a `FeatureTipID` case and its strings (`HelpApi`), a `Tip` type and its case in
`FeatureTipID.tip` (`Help`; the switch is exhaustive, so the compiler asks for it), a case in
`FeatureTipsController`'s mapping, `.featureTip(_:arrowEdge:)` at the anchor, and a `FeatureTipEvent`
reported from the feature where the action happens. The tips' datastore isn't reset by anything a user does
until KEEP-166 adds **Show tips again** in Help. A root that doesn't set `\.featureTipAnchoring` shows no tips:
on Android that is its normal state and nothing is logged, on Apple it means the root forgot the hook and
the missing anchoring logs an error. `FeatureTipsScreenshotTests` fails in both cases. Android can later
show tips with its own `FeatureTipAnchoring`, without changes in the features. `HelpApi` isn't in the Android
app's dependency list yet, so nothing has compiled it under Skip yet; adding it there is a prerequisite for
the Android tip work.
