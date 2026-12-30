import CoreUtilities
import SwiftUI

/// Relays "open Settings" requests from the gear button on every tab root
/// (`TabNavigationScreen`) to the view that presents the Settings sheet.
///
/// The owner (`MainTabView`) injects one instance through `\.settingsNavigationHandler`
/// and presents the sheet from the `.task` that reads ``openSettingsRequests()``. The root is
/// never covered, so no request can be missed while nobody reads.
public final class SettingsNavigationHandler {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Streams one value per gear button tap, until the reading task is cancelled.
    public func openSettingsRequests() -> AsyncStream<Void> {
        requests.events()
    }

    /// Requests the Settings sheet.
    public func openSettings() {
        requests.send(())
    }

    // MARK: - Private Variables

    private let requests = EventBroadcast<Void>()
}

/// Environment key for SettingsNavigationHandler.
private struct SettingsNavigationHandlerKey: EnvironmentKey {
    static let defaultValue = SettingsNavigationHandler()
}

extension EnvironmentValues {
    /// Opens the Settings sheet from anywhere below its owner.
    public var settingsNavigationHandler: SettingsNavigationHandler {
        get { self[SettingsNavigationHandlerKey.self] }
        set { self[SettingsNavigationHandlerKey.self] = newValue }
    }
}
