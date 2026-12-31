import AppLockApi
import CoreUtilities
import Foundation

/// UserDefaults keys of App lock. Device-only on purpose: a lock protects one phone, so it never
/// travels with the synced document (ADR 0035). `UITestLaunchConfigurator` clears them on reset.
public enum AppLockPreferenceKey: String, CaseIterable {
    case enabled = "appLock.enabled"
    case delay = "appLock.delay"
}

extension UserDefaultsStorageProtocol {
    var appLockEnabled: Bool {
        get { value(forKey: AppLockPreferenceKey.enabled.rawValue) ?? false }
        nonmutating set { set(newValue, forKey: AppLockPreferenceKey.enabled.rawValue) }
    }

    var appLockDelay: AppLockDelay {
        get {
            (value(forKey: AppLockPreferenceKey.delay.rawValue) as String?)
                .flatMap(AppLockDelay.init(rawValue:)) ?? .immediately
        }
        nonmutating set { set(newValue.rawValue, forKey: AppLockPreferenceKey.delay.rawValue) }
    }
}
