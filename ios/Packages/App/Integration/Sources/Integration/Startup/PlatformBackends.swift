import CoreUtilities
import Icons

/// Hands the shared packages their iOS implementations that are not resolved through the container: the
/// backends of singletons such as `Logger.shared`.
public enum PlatformBackends {
    // MARK: - Public Methods

    /// Installs them, once. Call it first thing at launch, and from every entry point that can start the
    /// process without the app's `init` (the App Intents' `IntentEntryPoints`).
    public static func install() {
        _ = installed
    }

    // MARK: - Private Variables

    private static let installed: Void = {
        CoreUtilities.Logger.shared.use(OSLogBackend())
        IconSuggester.shared.use(NLWordLemmatizer())
    }()
}
