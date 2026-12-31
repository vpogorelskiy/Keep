# 0093. Analytics and crash reports on Android: Firebase's Kotlin SDK, started only after consent (2026-12-31)

Status: Accepted (KEEP-148). Part of the Android plan (ADR 0080, milestone m-8). Applies ADR 0050 (consent) and 0070 (the config
outside the repo) to Android.

**Decision:**
- **Consent is decided in tested Swift.** `UsageReporting`, a target of `android/Package.swift`, has `AndroidAnalyticsService` over the
  protocol `ReportingSDK`. The stored answer and the switch are the shared `AnalyticsConsentController`; the question is
  `IntroGuide`, now in `shared/`. The Kotlin code (`FirebaseReporting.kt`) only makes the calls.
- **Firebase starts after Share, never before.** Its library starts itself from a content provider at launch, which already registers
  an installation with Google. The manifest removes that provider, and the app calls `FirebaseApp.initializeApp` after consent. The
  manifest also turns both kinds of collection off by default.
- **Firebase's Kotlin SDK, used directly.** Google's code is 1.0 MB of bytecode in the release APK (of 216 MB; `apkanalyzer dex packages`,
  `com.google`). SkipFirebase wasn't built: it would bring the same libraries plus its own bridge.
- **Crashlytics is held at 20.0.6.** From 21.1.0 it uploads a heap dump after an out-of-memory crash on Android 17 and later, when
  Google's servers say so; an app can't refuse. Keep's heap holds amounts and names. 20.1.0 to 21.0.1 already prepare such dumps.
  An update needs this checked again.
- **Turning the switch off deletes more than the SDK does.** `deleteUnsentReports()` covers only reports of earlier launches. Keep also
  deletes the error files of the running launch, empties the queue of Google's transport library and cancels its upload jobs. The
  next launch without consent deletes every file Firebase left, its installation ID included. If deleting fails, sharing stays off
  until it works, so old data is never sent by a later Share.
- **Both apps take the events of view actions from one place:** `ViewActionAnalyticsMapper` is now `shared/Services/ActionAnalytics`.
- **Reports carry no messages.** `recordError` sends domain, code and the app's metadata. Of a crash, Crashlytics gets the types and
  stack traces of the exceptions without their messages, which can quote a file name; logcat keeps the original.
- **No crash reports of native code.** `firebase-crashlytics-ndk` would add them, as minidumps with the memory of every thread's stack,
  where amounts and names can be. Swift crashes are in Play Console's Android vitals, with the symbols of the App Bundle.
- **No ads.** The manifest removes `AD_ID`, the two ad services permissions and the install referrer's, and turns the advertising ID,
  ad storage, ad user data and ad personalization off.
- **The config** is read from `~/.config/keep/android/firebase/<Debug|Release>/google-services.json` and becomes string resources, by
  application id. Release without it doesn't build; debug builds with a warning and sends nothing.
- **Debug builds are `com.vpogorelskiy.keep.dev`,** an app of its own in Firebase and on the phone, so tests don't reach the real
  statistics.
- **The question takes the place of the tabs** (`KeepRootView`), where iOS lays it over them: on Android every sheet is a window above
  the content, and TalkBack would reach the tabs behind.

**Why:** the promise in the privacy policy is "nothing is sent unless you choose Share", and "never sent: amounts, descriptions, names".
The SDK's own defaults break both.

**Rejected alternatives:**
- *SkipFirebase:* the same Google libraries with a wrapper. It pins a BoM of its own and would bring the Firebase iOS SDK into the
  Android package's graph, because Skip also builds the app module for iOS. Its `record(error:)` sends the error's description.
- *Keeping the content provider with collection off:* the installation is registered all the same (ADR 0050).
- *The google-services Gradle plugin:* it reads the file only from inside the project, so the private file would have to be copied
  there.
- *The Crashlytics Gradle plugin now:* only needed to upload the mapping file, which is the release pipeline's work (KEEP-152).
- *The current Crashlytics with heap dumps turned off in the console:* a setting nobody sees in the code, on Google's side.
- *A `platform` parameter on each event:* Analytics has the dimension Platform, filled from the app's data stream.

**Consequence:**
- Obfuscated Kotlin stack traces of release builds are unreadable in Crashlytics until KEEP-152 uploads the mapping file. Its plugin
  then makes the build id, and `res/values/crashlytics.xml` goes.
- Files and tables of the SDK are named in `FirebaseReporting.kt`; an update of the SDK can rename them. The steps in
  `android/README.md` show how to check.
- `screen_view` events are missing from the time of Share until the app next comes back from the background: the SDK drops them, as it
  started after the activity and takes the app for a background one. It has no call to correct that, and restarting the activity
  would be visible. Other events are sent, and every later launch is complete.
- An answer restored from a backup on another phone counts there, as on iOS.
