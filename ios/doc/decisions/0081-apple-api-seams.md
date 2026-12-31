# 0081. Apple-only APIs sit behind seams in the shared packages (2026-12-22)

Status: Accepted (KEEP-137). Follows 0080 (Go for Skip) and 0073 (storage-provider seam); 0057 (module graph) holds the lint.

**Context:** The Android app (Skip, ADR 0080) builds the shared packages from `ios/Packages`. A package that imports
UIKit, CryptoKit, `os`, UserNotifications or another Apple-only framework can't build there, and an id computed
with a different hash on each platform would corrupt the synced file.

**Decision:**
- **Shared code imports no Apple-only framework.** Shared means the `Sources/` of: Core except CoreUI (and
  except `Presentation/` folders inside Core), StorageApi, AutomergeStoreApi, SQLiteStore, AutomergeStore, every
  `*Api` package, and every `Domain/` folder of a feature. The list of frameworks (UIKit, CryptoKit, NaturalLanguage,
  Network, `os`, OSLog, UserNotifications, StoreKit, LocalAuthentication, Speech, AVFoundation, TipKit,
  UniformTypeIdentifiers) and the scope are in `ios/scripts/check_module_graph.py`; `fastlane lint` fails on a hit
  and gives the fix. Combine is banned in
  every package, the Apple-only ones too, since KEEP-136 (ADR 0074).
- **Three kinds of fix**, by what the code is:
  - *A capability that differs per platform* → a small protocol in a shared package, written in the app's
    terms and not in the shape of the iOS API; the iOS implementation in Integration (`Platform/`); a fake in
    tests; reached through Deps or a Container key. Android writes its own implementation in its own
    composition root (KEEP-140).
  - *A computation whose result is part of a file format* → one shared pure-Swift implementation, no protocol, so
    two platforms can't drift. Here: `SHA1Hasher`, `SHA256Hasher` and `HexEncoding` in CoreDomain, for the ids of
    `OccurrenceID` and `MerchantKey` (`docs/contracts/sync-document.md`). The contract's vectors and the NIST
    vectors pin them; a CoreDomain test compares them with CryptoKit on every length around the block boundaries
    and on seeded random inputs.
  - *The logger, which code everywhere reaches through `Logger.shared`* → a backend set once at launch by
    `OSLogBackend.install()` (Integration), called first in `KeepApp.init` and at the top of every
    `IntentEntryPoints` method, because an App Intent can start the process on its own path. Until then the
    default backend works (standard error). Tests build their own `Logger` and never replace the shared one's
    backend, because test classes run in parallel. Other collaborators are injected: `IconSuggester` takes its
    `WordLemmatizing` in `init`, and Integration's `iconSuggester` key builds it with `NLWordLemmatizer` for the
    icon picker's views factory.
- **The seams:**

  | What | Protocol (package) | iOS implementation (Integration) |
  |---|---|---|
  | Log output | `LogBackend`, `LogLevel` (CoreUtilities) | `OSLogBackend` |
  | Icon-name base forms | `WordLemmatizing` (Icons) | `NLWordLemmatizer` |
  | Online state | `ConnectivityService` → `AsyncStream<Bool>` (CoreUtilities) | `NetworkReachability` (`NWPathMonitor`) |
  | App icon badge | `AppBadgeSetting` (CoreUtilities) | `UserNotificationBadgeSetter` |
  | Background time after an intent | `BackgroundTaskExtending` (CoreUtilities) | `UIApplicationBackgroundTasks` |
  | Recurring reminders | `RecurringReminderNotificationCentering`, `RecurringReminderRequest` (RecurringApi) | `UserNotificationReminderCenter` |
  | Speech recognition | `SpeechRecognizing` (VoiceInputApi, since KEEP-147) | `SpeechRecognizerService` |
  | Voice draft notifications | `DraftNotifying`, `NotificationAuthorizing` (VoiceInput, since KEEP-147) | `UserNotificationDraftNotifier` |
  | Apple Pay payment notifications | `NotificationPosting`, `PaymentNotificationRequest` (WalletPayments) | `UserNotificationPaymentPoster` |

- `ConnectivityService` is a stream, and SharedAccess reads it directly since KEEP-136.

**Out of scope, and why:** CoreUI and AppUI (the UI layer: Android has its own, ADR 0080), AppleFileStorage (Apple
file access by design, ADR 0073), the AppLock, AppReview and Monetization services, DevTools, and the feature
`Presentation` and `Siri` folders. VoiceInput's Speech and AVFoundation code moved behind its seam with the Android voice
input (KEEP-147, ADR 0089).

**Closed gaps:** TipKit was in `HelpApi`, because features anchor tips through it. KEEP-193 moved it to `Help`:
`.featureTip` hands the view to the `FeatureTipAnchoring` in the SwiftUI environment, and Integration sets the TipKit
one at the app's root (ADR 0062). UniformTypeIdentifiers was in StorageApi, which now holds only the document's type
identifier as a string (`AutomergeDocumentFileNaming.typeIdentifier(in:)`); the iOS file pickers build the `UTType`
from it (`UTType.document(identifier:fileExtension:)`).

**Rejected alternatives:**
- *swift-crypto for SHA-1 and SHA-256:* a new external dependency whose build under Skip was unverified, and a
  C target on Android. About 150 lines of hash code with test vectors cost less than the risk.
- *A hashing protocol with CryptoKit on iOS and another implementation on Android:* two code paths for ids that
  must be identical.
- *`#if canImport(os)` (or `#if canImport(UIKit)`) inside shared files:* leaves the Apple code in the shared
  package, needs a carve-out in the lint, and hides which platform runs what.
- *Passing a logger through Deps:* over 120 files call `Logger.shared`; the change is large and gains nothing a
  backend swap doesn't give.
- *A backend set at launch for `IconSuggester.shared` too:* one rule for both statics, but the icon picker is
  the suggester's only consumer, and an entry point that forgot the install would lose the lemmas without any
  error. Injected, a missing lemmatizer does not compile.
- *A `PlatformBackends` type grouping the launch-time backends:* with only the logger left it wrapped one line;
  `OSLogBackend.install()` says what it does.
- *Dropping the icon lemmas:* `testDefaultNamesSuggestTheirDefaultIcon` passes without them, so the defaults
  don't need them, but suggestions for inflected words in the languages Apple has lemmas for would get worse.
- *Leaving `NWPathMonitor` behind SharedAccess's Deps only:* worked, but it gave Android and a second consumer
  (the Google Drive provider, KEEP-154) no named seam.
- *A baseline list of known hits in the lint:* used while the hits were removed, one phase at a time, and deleted
  once it was empty.

**Consequences:** A new Apple-only import in shared code fails lint with the fix named. `CoreUI`'s
`UITestLaunchConfigurator` still logs through `os.Logger`, since CoreUI isn't shared. The protocols are written for
iOS and one fake; KEEP-147, 150 and 154 may reshape them when the Android side shows what it needs.
