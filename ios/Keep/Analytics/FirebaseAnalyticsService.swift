import Analytics
import CoreUtilities
import FirebaseAnalytics
import FirebaseCore
import FirebaseCrashlytics
import Foundation
import os

/// Firebase Analytics + Crashlytics behind `AnalyticsService` (ADR 0050).
///
/// Firebase isn't configured at launch: `FirebaseApp.configure()` alone already registers a Firebase
/// installation with Google (Firebase Sessions asks for its ID before checking any collection flag). It runs
/// only once the user has chosen Share, when `AnalyticsConsentController` calls `setCollectionEnabled(true)`.
/// Until then events and errors go nowhere.
///
/// The config file (`GoogleService-Info.plist`) isn't in the repo (ADR 0070): a build without one, such as Debug
/// from a fresh clone or in Xcode Cloud, never configures Firebase, and Share then changes nothing.
final class FirebaseAnalyticsService: AnalyticsService {
    // MARK: - Public Variables

    /// Whether this launch has configured Firebase. Kept here rather than asked from `FirebaseApp.app()` or
    /// `allApps`, which log a "not configured" message on every call while there is no consent.
    var isConfigured: Bool {
        configured.withLock { $0 }
    }

    // MARK: - Constructors

    /// Uses the config file the build copied into the app, if any.
    convenience init() {
        self.init(configFile: Bundle.main.url(forResource: Constants.configFileName, withExtension: "plist"))
    }

    /// - Parameter configFile: Firebase's config file; nil when the build has none.
    init(configFile: URL?) {
        self.configFile = configFile
    }

    // MARK: - Public Methods

    func track(_ event: AnalyticsEvent) {
        // No consent yet (or none in this launch): nothing is configured to send it.
        guard isConfigured else { return }
        let params: [String: Any] = event.parameters

        if event.name == "screen_view" {
            let parameters = [AnalyticsParameterScreenName: event.parameters["screen_name"] as Any]
            Logger.shared.debug("[Analytics] Log screen view: \(AnalyticsEventScreenView); Parameters: \(parameters);")
            FirebaseAnalytics.Analytics.logEvent(
                AnalyticsEventScreenView,
                parameters: parameters
            )
        } else {
            Logger.shared.debug("[Analytics] Log event: \(event.name); Parameters: \(params);")
            FirebaseAnalytics.Analytics.logEvent(
                event.name,
                parameters: params.isEmpty ? nil : params
            )
        }
    }

    func recordError(_ error: Error, metadata: [String: String]) {
        Logger.shared.debug("[Analytics] recordError: \(error); metadata: \(metadata);")
        guard isConfigured else { return }
        // Never the error's own `userInfo`: it can hold the user's data.
        Crashlytics.crashlytics().record(error: ReportableError(error, metadata: metadata).nsError)
    }

    /// One switch for Analytics and crash reports, following the user's answer to "Share usage statistics"
    /// (`AnalyticsConsentController`, ADR 0050). Turning it on configures Firebase first if this launch hasn't;
    /// Info.plist keeps both off until this is called with `true`. Turning it off also drops what's kept on the
    /// device: the Analytics app-instance ID and any crash reports not sent yet. With Firebase never configured
    /// in this launch there is nothing to switch off.
    func setCollectionEnabled(_ enabled: Bool) {
        // Called only by `AnalyticsConsentController` on the main actor, so two calls never race; the lock
        // only guards the flag that `track` and `recordError` read from any thread. Firebase is configured
        // outside the lock, in case it calls back into this service.
        if enabled, !isConfigured {
            guard let options = firebaseOptions() else { return }
            Logger.shared.info("[Analytics] configuring Firebase after consent")
            FirebaseApp.configure(options: options)
            configured.withLock { $0 = true }
        }
        guard isConfigured else { return }
        FirebaseAnalytics.Analytics.setAnalyticsCollectionEnabled(enabled)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(enabled)
        if !enabled {
            FirebaseAnalytics.Analytics.resetAnalyticsData()
            Crashlytics.crashlytics().deleteUnsentReports()
        }
    }

    // MARK: - Private Variables

    private let configFile: URL?
    private let configured = OSAllocatedUnfairLock(initialState: false)

    // MARK: - Constants

    private enum Constants {
        static let configFileName = "GoogleService-Info"
    }
}

// MARK: - Private Methods

private extension FirebaseAnalyticsService {
    /// The options from `configFile`, or nil (logged) when there is none or it can't be read.
    func firebaseOptions() -> FirebaseOptions? {
        guard let configFile else {
            Logger.shared.info("[Analytics] no Firebase config in this build; analytics stays off")
            return nil
        }
        guard let options = FirebaseOptions(contentsOfFile: configFile.path) else {
            Logger.shared.error("[Analytics] Firebase config can't be read; analytics stays off")
            return nil
        }
        return options
    }
}
