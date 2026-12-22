#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import SwiftUI

/// Relays "open Settings" requests from the gear button on every tab root
/// (`TabNavigationScreen`) to the view that presents the Settings sheet.
///
/// The owner (`MainTabView`) injects one instance through `\.settingsNavigationHandler`
/// and presents the sheet when `openSettingsRequests` emits.
public final class SettingsNavigationHandler: ObservableObject {
    // MARK: - Public Variables

    /// Emits once per gear button tap.
    public let openSettingsRequests = PassthroughSubject<Void, Never>()

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Requests the Settings sheet.
    public func openSettings() {
        openSettingsRequests.send()
    }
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
