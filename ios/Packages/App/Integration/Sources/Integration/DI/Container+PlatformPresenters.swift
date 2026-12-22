import AppleSystemUI
import CoreUI
import FactoryKit

extension Container {
    /// The UIKit system presentations behind CoreUI's ``PlatformPresenters`` (ADR 0082).
    ///
    /// ``KeepRootView`` puts them into the environment.
    var platformPresenters: Factory<any PlatformPresenters> {
        self { MainActor.assumeIsolated { ApplePlatformPresenters() } }
            .singleton
    }
}
