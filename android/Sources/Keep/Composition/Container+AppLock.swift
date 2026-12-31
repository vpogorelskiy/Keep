import AppLock
import FactoryKit

extension Container {
    /// App lock's authentication on Android.
    func registerAppLock() {
        deviceAuthenticator.register {
            MainActor.assumeIsolated { AndroidDeviceAuthenticator() }
        }
    }
}
