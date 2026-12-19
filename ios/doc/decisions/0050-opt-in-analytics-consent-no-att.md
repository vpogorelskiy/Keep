# 0050. Analytics and crash reports only after opt-in consent; no ads SDKs and no ATT prompt (2026-12-01, KEEP-114)

Status: Accepted.

**Decision:**
- Nothing reaches Google until the user agrees. **Firebase isn't configured at launch:**
  `FirebaseApp.configure()` alone already registers a Firebase installation with Google (Firebase Sessions,
  which Crashlytics pulls in, asks Firebase Installations for its ID before checking any collection flag;
  `FirebaseDataCollectionDefaultEnabled = NO` doesn't stop it). `FirebaseAnalyticsService` configures
  Firebase the first time collection is switched on: at launch when the stored answer is Share, or right
  when the user chooses it. Until then events and errors are dropped. `Info.plist` also turns both off by
  default (`FIREBASE_ANALYTICS_COLLECTION_ENABLED`, `FirebaseCrashlyticsCollectionEnabled` = `NO`), so a
  configured Firebase never starts collecting on its own.
- On first launch a full-screen question asks with two buttons of the same style and size, **Share** and **Not now**, and no preselected control. It's asked once; Not now
  is final, and the **Share usage statistics** switch at the bottom of About › Support (Settings header card) changes the answer at any time, taking
  effect right away. Installs from before this change (TestFlight) see the question once too.
- **Where it lives:** the question is the first step of the **first-launch intro**, a feature module of its
  own (`IntroGuide` + `IntroGuideApi`) that later guidance screens join. `IntroGuideCoordinator` derives
  the pending steps from where each step keeps its answer; `AppRootView` shows the intro while
  `IntroGuideStatusProviding.isPending`. The consent state and its effect on Firebase stay in the Analytics
  package (`AnalyticsConsentController`), which has no UI; Settings reads the same controller.
- **One switch for Analytics and crash reports.** `AnalyticsService.setCollectionEnabled(_:)` turns both
  on or off. Turning them off also calls `Analytics.resetAnalyticsData()` (a new app-instance ID) and
  `Crashlytics.deleteUnsentReports()`.
- The answer is `AnalyticsConsent` (`notAsked` / `shared` / `notShared`), stored per device in
  UserDefaults (`analytics.consent`), never in the space file. `AnalyticsConsentController` (Analytics
  package) owns it and applies it on every launch from `AppLaunchTasks.runBeforeFirstFrame()`. Firebase
  keeps its own persisted flag, but the stored answer is the source of truth. An unknown stored value
  reads as `notAsked`.
- **No ads code:** the app links `FirebaseAnalyticsCore` (no IDFA, no AdSupport) instead of
  `FirebaseAnalytics`. `GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS`,
  `GOOGLE_ANALYTICS_REGISTRATION_WITH_AD_NETWORK_ENABLED` and
  `GOOGLE_ADS_ON_DEVICE_CONVERSION_EVENT_DATA_ENABLED` are `NO`. In the Firebase / GA4 console the project
  has no Google Ads link and Google signals stay off (console settings, kept by the project owner).
- **No vendor identifier** (KEEP-038): `GOOGLE_ANALYTICS_IDFV_COLLECTION_ENABLED` is `NO`, so Analytics doesn't
  send Apple's identifier for vendor (shared by every app of the same developer on a device). Its own random
  app-instance ID is enough to count installations.
- **No App Tracking Transparency prompt.** The app doesn't track in Apple's sense: it doesn't link its
  data with other companies' data for advertising and doesn't share it with data brokers.
- UI and screenshot tests answer with `--ui-analytics-consent not-shared` (`BaseUITest`), so they never
  see the question; `IntroGuideUITests` launches without it. `--uitesting` keeps Firebase out of
  every UI-test launch whatever the answer.

**Why:**
- App Review Guideline 5.1.1(ii): collecting user or usage data needs consent, "even if such data is
  considered to be anonymous", and the user must be able to withdraw it. 5.1.1(iv): don't manipulate
  people into consenting, hence buttons of equal weight.
- GDPR and ePrivacy: Firebase stores an app-instance ID on the device and Crashlytics an installation
  ID. Neither is needed for the app to work, so both need opt-in consent. A pre-ticked box or a switch
  that starts on isn't consent (GDPR Recital 32; CJEU *Planet49*, C-673/17).
- Product principle "Privacy first": usage data shouldn't go to Google silently.
- One switch is simpler to explain in the privacy policy and in the UI than two rules.

**Rejected alternatives:**
- *A switch that starts on, with one Confirm button:* opt-out, not valid consent in the EU/UK.
- *A switch that starts off, with one Continue button:* valid, but very few people turn it on.
- *Opt-out in Settings only, collecting by default:* not consent at all.
- *Crashlytics always on as "diagnostics", outside the choice:* crash reports carry a device-scoped ID and
  aren't strictly necessary, so they need consent as well; two rules would also be harder to explain.
- *Showing the ATT prompt anyway:* the app doesn't track, and the prompt would suggest it does.
- *Storing the answer in the space file:* consent belongs to a person on a device, not to a shared space;
  members of a shared space choose for themselves.
- *Asking again later after Not now:* repeated asking pressures people into agreeing (5.1.1(iv)).
- *The question as a screen in AppUI, or in the Analytics package:* AppUI is only the composition root, and
  a Core package shouldn't carry feature UI. An intro module also gives the coming guidance screens a home.
- *An analytics event for the answer:* Not now can never be sent, so it would only ever count Share.
- *Configuring Firebase at launch with collection off:* verified on 2026-12-01 to still call
  `firebaseinstallations.googleapis.com` before any answer, also with `FirebaseDataCollectionDefaultEnabled`.

**Consequence:**
- Android follows the same rule (`docs/contracts/analytics-events.md` → Consent).
- The privacy policy (KEEP-038) and the App Store privacy label describe Analytics and crash reports as
  optional, off until the user agrees, not linked to the user and not used for tracking.
- `google-ads-on-device-conversion-ios-sdk` stays in `Package.resolved`: `GoogleAppMeasurement` declares
  it as a package dependency, so SPM resolves it, but nothing links it.
- A new analytics or diagnostics SDK goes behind the same switch, and is started there, not at launch.
- Without consent there is no Crashlytics crash handler. After the user turns sharing off, Firebase stays
  configured (collection off) until the app is next launched.
