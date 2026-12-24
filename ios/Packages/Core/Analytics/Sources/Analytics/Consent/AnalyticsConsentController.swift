import CoreUtilities
import Foundation
import Observation

/// Services `AnalyticsConsentController` needs.
public protocol AnalyticsConsentControllerDeps {
    var storage: UserDefaultsStorageProtocol { get }
    /// Read on every use, so the service the app target registers at launch (Firebase) is the one switched.
    var analyticsService: any AnalyticsService { get }
}

/// Holds the user's answer to "Share usage statistics" and applies it to the analytics service
/// (ADR 0050). Info.plist keeps Firebase Analytics and Crashlytics off by default; only
/// `.shared` turns them on. The stored answer is the source of truth and is applied on every launch.
///
/// Read by the first-launch intro (IntroGuide) and the Share usage statistics switch in About › Support.
@MainActor
@Observable
public final class AnalyticsConsentController {
    public typealias Deps = AnalyticsConsentControllerDeps

    // MARK: - Public Variables

    public private(set) var consent: AnalyticsConsent
    /// Called synchronously after the consent changed. `IntroGuideCoordinator` sets it; the last
    /// pending step must leave with the answer, in the same run-loop turn.
    @ObservationIgnored public var onConsentChange: ((AnalyticsConsent) -> Void)?

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
        self.consent = Self.storedConsent(in: deps.storage)
    }

    // MARK: - Public Methods

    /// Applies the stored answer to the analytics service. Call once at launch, before the first frame.
    public func start() {
        guard !hasStarted else { return }
        hasStarted = true
        Logger.shared.info("[Analytics] consent at launch: \(consent.rawValue)")
        deps.analyticsService.setCollectionEnabled(consent.allowsCollection)
    }

    /// Stores the user's answer and applies it right away.
    ///
    /// Share on the consent screen or the Settings toggle turned on (`true`), Not now or the toggle turned
    /// off (`false`).
    public func choose(shared: Bool) {
        let newConsent: AnalyticsConsent = shared ? .shared : .notShared
        deps.storage.set(newConsent.rawValue, forKey: .analyticsConsent)
        consent = newConsent
        Logger.shared.info("[Analytics] consent: \(newConsent.rawValue)")
        deps.analyticsService.setCollectionEnabled(newConsent.allowsCollection)
        onConsentChange?(newConsent)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private var hasStarted = false
}

// MARK: - Private Methods

private extension AnalyticsConsentController {
    static func storedConsent(in storage: UserDefaultsStorageProtocol) -> AnalyticsConsent {
        guard let raw: String = storage.value(forKey: .analyticsConsent) else { return .notAsked }
        guard let consent = AnalyticsConsent(rawValue: raw), consent != .notAsked else {
            // A value this version doesn't know: ask again, and collect nothing until then.
            Logger.shared.warning("[Analytics] unknown stored consent '\(raw)'; asking again")
            return .notAsked
        }
        return consent
    }
}
