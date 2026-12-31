# 0090. App lock on Android: a dialog window over a content that stands still (2026-12-31)

Status: Accepted (KEEP-149). Part of the Android plan (ADR 0080, milestone m-8). Extends ADR 0035; amends ADR 0087 (where
`AppLock` is).

**Decision:**
- **One package, `shared/Services/AppLock`.** The controller, `AppLockPolicy`, the preferences, the strings and both screens are
  shared. iOS's `LocalDeviceAuthenticator` and `UIWindow` presenter are in it behind `#if os(iOS)`. Android's part is in the
  app: `Sources/Keep/AppLock` (authentication, bridge), `Sources/Keep/Skip/DeviceOwnerAnswer.kt` (the prompt's answer) and
  `AppLockWindow.kt` (the window).
- **The lock is a full-screen dialog of the activity.** SkipUI draws every sheet, full-screen cover (Settings) and alert in a
  dialog window above the root view, and of two such windows the later one is on top.
- **While it is up, the content doesn't recompose.** The activity's content runs in a recomposer whose frame clock
  `AppLockWindow` pauses. A sheet or alert that becomes due meanwhile, such as the one for a shared file just picked, is made
  after the unlock. So nothing can open above the lock. Work outside the views (opening the file, hydration) goes on.
- **It fails closed.** The content view is hidden before the window is shown, and comes back only in the state `unlocked`. The
  controller starts in `onCreate`, before the first frame, so a process that was killed starts locked. A time in the background
  that can't be measured locks.
- **`FLAG_SECURE` is on Keep's windows as long as App lock is on,** locked or not: the system can take the recents
  picture before the app hears that it was left. A sheet copies the flag when it opens, so `AppLockWindow` also sets it on
  the windows that are open when the option changes (Android 10 and later). The lock window has no data and needs no flag.
- **The prompt is androidx's `BiometricPrompt` with class 2 biometrics or the device credential** (PIN, pattern, password), the
  counterpart of `deviceOwnerAuthentication`. Without a screen lock App lock is unavailable, and it turns itself off when the
  screen lock is removed (ADR 0035). Only `KeyguardManager.isDeviceSecure == false` says so; any other failure keeps the lock.
- **A picker or another app's screen counts as leaving.** With Immediately, Keep asks again after the system's file picker.
- **Android names no single method when it can't know it:** a phone with a fingerprint reader and face unlock says
  "biometrics", because the system tells which sensors there are, not which one is set up.

**Why:** the lock has to cover everything the app can show, on Android as on iOS, and a second place to decide when to lock
would drift from the first.

**Rejected alternatives:**
- *A Compose overlay above the navigation host* (what the task proposed): sheets, Settings and alerts would lie over it.
- *An activity of its own for the lock:* it starts a moment after the app is back on screen, so the content would flash; started
  on leaving instead, it would lie over the system's file picker.
- *Raising the lock window again when another one opens:* the other one is visible for a frame first.
- *Closing every sheet when locking:* half-typed input would be lost (ADR 0035).
- *`FLAG_SECURE` only while locked,* so that the owner can take screenshots: with a delay of 1 or 5 minutes the app isn't
  locked yet when the recents picture is taken.
- *`setRecentsScreenshotEnabled(false)`:* Android 13 and later only, and it leaves screen recording and casting open.
- *Class 3 biometrics with a key in the Keystore:* the lock protects no key, many phones' face unlock is class 2, and before
  Android 11 class 3 can't be combined with the device credential.
- *No lock after the app's own picker:* the phone can be left lying there with the picker open.

**Consequence:**
- With App lock on, Android refuses screenshots of Keep or makes them black. That is what the owner asked for, and no text in
  the app says so.
- A window the app opens without Compose (a platform `Dialog`, a view added to the window manager) would lie over the lock. Use
  SkipUI's presentations, or teach `AppLockWindow` about it.
- What must happen while the app is locked can't hang on a view's update (`onChange`, a new `.task`): it waits for the unlock.
  A `.task` that already ran before the lock goes on, so listen there, as the voice sheet does to stop the microphone: Android's `onStop` posts
  `appDidEnterBackground`.
- Android 9 and 10 ask for the PIN on a screen of its own that sends the app to the background. `promptMayLeaveApp` keeps a
  cancel there from starting the next prompt.
