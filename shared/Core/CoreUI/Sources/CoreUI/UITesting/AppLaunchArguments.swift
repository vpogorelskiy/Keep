/// Launch arguments that UI tests and screenshots pass to the app.
public enum AppLaunchArguments {
    public static let uiTesting = "--uitesting"
    public static let resetStorage = "--reset-storage"
    /// Answers the first-launch usage statistics question so the consent screen doesn't
    /// show. The next argument is `shared` or `not-shared`. `BaseUITest` passes `not-shared`.
    public static let analyticsConsent = "--ui-analytics-consent"
    public static let disableAnalytics = "--disable-analytics"
    /// Opens the developer-only design system gallery full screen on launch.
    public static let designSystemGallery = "--design-system-gallery"
    /// Loads the named data fixture (e.g. `--ui-fixture demo`) into the store at launch, after
    /// hydration. The value is the next argument. Used by screenshot UI tests.
    public static let uiFixture = "--ui-fixture"
    /// Replaces speech recognition with a script: the next argument is the transcript the "user" says
    /// (empty for silence). Parsing then always uses the regex parser, so results are deterministic.
    public static let voiceTranscript = "--ui-voice-transcript"
    /// With `voiceTranscript`: speech recognition can't start.
    public static let voiceUnavailable = "--ui-voice-unavailable"
    /// With `voiceTranscript`: the voice sheet opens frozen in a state, for screenshots. The next
    /// argument is a `VoiceCapturePreset` (`listening`, `understanding`, `noSpeech`, …).
    public static let voicePreset = "--ui-voice-preset"
    /// Keeps the outlines of voice-filled fields from fading, for screenshots.
    public static let voiceHoldOutlines = "--ui-voice-hold-outlines"
    /// Freezes the recovery screen in a state, for screenshots. The next argument is a
    /// `DocumentRecoveryPreviewCase` (`fileProblem`, `stillCantOpen`, …).
    public static let recoveryCase = "--ui-recovery-case"
    /// Shows a Shared access sheet or screen state with fixed iCloud facts, for UI tests and screenshots.
    ///
    /// The next argument is a `SharedAccessPreviewCase` (`join`, `viewOnlyShare`, `activeOwner`, …).
    public static let sharedAccessCase = "--ui-shared-access-case"
    /// Replaces Face ID / the passcode with a stand-in, since the simulator has neither. The next
    /// argument is `available` (authentication succeeds), `unavailable` (no passcode) or `locked`
    /// (App lock already on: the first, automatic prompt is cancelled, then the Unlock button works).
    public static let appLock = "--ui-app-lock"
    /// Seeds the support card's facts (30 transactions, counting for 15 days, not shown yet), so Overview
    /// shows the one-time card. Used by UI and screenshot tests.
    public static let supportCard = "--ui-support-card"
    /// Seeds Settings › Apple Pay. The next argument is `connected`: every setup step
    /// recorded and two cards, one assigned to the `apple-pay` fixture's "Everyday Card".
    public static let applePay = "--ui-apple-pay"
    /// Shows TipKit tips regardless of their rules, for screenshots. The next argument is
    /// `showTipsAll`, `showTipsNone` or comma-separated `FeatureTipID` raw values
    /// (`hold-to-speak,split-receipt`). Without it, UI-test launches hide every tip, and
    /// `resetStorage` also resets the tips' datastore.
    public static let showTips = "--ui-show-tips"
    /// The `showTips` value that shows every tip.
    public static let showTipsAll = "all"
    /// The `showTips` value that forces no tip on: the tips follow their rules.
    public static let showTipsNone = "none"
    /// Launch-environment key: path of a file the app mirrors its `Logger` output to. `BaseUITest`
    /// sets it per test and attaches the file to the result, so a failing test carries the app's log.
    public static let appLogFileEnvironmentKey = "ET_APP_LOG_FILE"
    /// Launch-environment key: CSV text that stands in for the file picked in the import flow.
    ///
    /// Since a UI test can't drive the system file picker reliably.
    public static let importCSVEnvironmentKey = "ET_UI_IMPORT_CSV"
}
