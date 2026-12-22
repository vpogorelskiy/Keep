import CoreUtilities
import Icons

/// Hands the shared packages their iOS implementations that are not resolved through the container: the
/// backends of singletons such as ``Logger/shared``.
public enum PlatformBackends {
    // MARK: - Public Methods

    /// Installs them, once. Call it first thing at launch, and from every entry point that can start the
    /// process without the app's `init` (the App Intents' ``IntentEntryPoints``).
    public static func install() {
        _ = installed
    }

    // MARK: - Private Variables

    private static let installed: Void = {
        wire(logger: .shared, suggester: .shared)
    }()
}

// MARK: - Internal Methods

extension PlatformBackends {
    /// Gives `logger` and `suggester` their iOS implementations. ``install()`` does it for the shared instances.
    static func wire(
        logger: CoreUtilities.Logger,
        suggester: IconSuggester
    ) {
        logger.use(OSLogBackend())
        suggester.use(NLWordLemmatizer())
    }
}
