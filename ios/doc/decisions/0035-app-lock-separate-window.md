# 0035. App lock: a window above the app, device-only settings (2026-11-12, KEEP-073)

Status: Accepted (2026-11-12)

**Decision:** App lock (Settings › Privacy) lives in the `AppLock` service package (`AppLock` +
`AppLockApi`).

- **Where it draws:** `AppLockWindowPresenter` owns a second `UIWindow` in the app's scene at `windowLevel =
  .statusBar - 1`: above the app's window, which presents its sheets and alerts inside itself, and below the
  status bar. A window at `.alert + 1` was drawn but left out of the accessibility tree, so neither
  VoiceOver nor UI tests could reach the Unlock button. The window shows the lock screen (`locked`) or the
  app-switcher privacy cover (`privacyCovered`) and is hidden while `unlocked`. Locking makes it key and
  ends editing in the app's window, so the keyboard goes away; unlocking gives key status back. While
  locked, `AppRootView`'s content is also invisible and hidden from accessibility, so nothing shows in the
  moment before the window's first frame. Integration's `KeepRootView` (until ADR 0082: `AppRootView`) connects it
  with `.appLockScene(controller:presenter:)`, which forwards the scene phase and hands over the window scene.
- **When it locks:** `AppLockController.start()` runs from `AppLaunchTasks.runBeforeFirstFrame()`,
  synchronously in `KeepApp.init`, so a cold launch with App lock on is locked before the first
  frame. Going inactive shows the privacy cover, except while the app's own authentication prompt is up.
  Coming back from the background locks when the time in the background (on `CLOCK_MONOTONIC`, which keeps
  counting while the phone sleeps and which the device clock can't move) reaches the chosen delay:
  Immediately, 1 minute or 5 minutes. Face ID
  starts by itself once per lock and again after each return from the background; after a cancel,
  only the Unlock button asks while the app stays open.
- **How it authenticates:** `LAPolicy.deviceOwnerAuthentication` (Face ID, Touch ID or Optic ID, then the
  device passcode). Without a passcode the option is unavailable; if the passcode is removed while App lock
  is on, App lock turns itself off, since nothing can protect the app any more. Only LocalAuthentication's
  `passcodeNotSet` counts as "no passcode": any other failure to check keeps the setting and the lock as
  they are, so a passing error can't switch the lock off. A check that fails for a technical reason (not a
  cancel) shows nothing: the toggle snaps back or the lock screen stays. It is reported as `error_occurred`
  with an `AppLockAuthenticationError` (stage `unlock` or `toggle`, LocalAuthentication's code). Turning App
  lock on or off needs authentication; changing the delay doesn't (the app is already unlocked).
- **Where the setting lives:** UserDefaults (`appLock.enabled`, `appLock.delay`), never the synced
  document. The lock protects one phone; the person sharing the budget decides for their own.
- **Siri and Shortcuts:** the voice intents only add drafts and answer "draft saved", so they run while the
  app is locked. Any future intent that reads data (balances, totals, transactions) must set
  `authenticationPolicy = .requiresAuthentication`. Widgets (KEEP-075) have to hide amounts while App lock
  is on.
- **UI tests:** `--ui-app-lock available|unavailable|locked` swaps in `UITestDeviceAuthenticator` (Debug
  only), because the simulator has no passcode.

**Why:** Keep is sold as privacy-first and the PRD asks for an app lock (§4.4). The lock has to cover
everything the app can show, including sheets (Settings, forms), the document recovery screen
and alerts, and the app-switcher snapshot.

**Rejected alternatives:**
- An `.overlay` on `AppRootView`, like the recovery screen: sheets and alerts are presented above the root
  view, so they would stay visible over the lock.
- A `.fullScreenCover`: it can't be presented while a sheet is open, and stacking it on the open sheet breaks
  the "no sheet over a sheet" rule (ADR 0010).
- Closing every sheet before locking: unsaved form input (a half-typed transaction) would be lost each time
  the phone is put away.
- The privacy cover only at `.background`: the app-switcher card shows live content while the user is still
  choosing an app. The cost of covering at `.inactive` is that the cover also appears behind Control Center,
  Notification Center and the App Store purchase sheet.
- A blurred privacy cover (material plus a veil over the app): the blur, drawn in its own window, isn't
  captured in the app-switcher snapshot, which showed the plain background anyway. The cover is the app
  icon on the plain grouped background (2026-11-13).
- Locking on `Date()` differences: changing the device clock would skip the lock.
- Measuring on `ProcessInfo.systemUptime` (the first implementation): it stops while the phone sleeps, so
  a phone locked for an hour could count a minute and skip the 1- or 5-minute delay.
- An in-app PIN: one more secret to forget, and the device passcode already does the job.
- Syncing the setting in the document: the other person's phone would lock or unlock without their choice.

**Consequence:** Anything new that draws over the app in its own window must sit below `.statusBar - 1`. New
App Intents must decide whether they read data and set `authenticationPolicy` accordingly. The lock window
doesn't inherit `AppRootView`'s environment: it gets the analytics service from the presenter and reads the
theme (`appColorScheme`) itself.

**Update (2026-12-31, KEEP-149):** Android has App lock too, with the same controller and policy (ADR 0090). The package moved
to `shared/Services/AppLock`. A time in the background that isn't a number or runs backwards now locks.
