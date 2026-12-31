import AboutApi
import Analytics
import SwiftUI

public final class AboutViewsFactoryImpl {
    // MARK: - Constructors

    /// - Parameter usageStatistics: the answer to "Share usage statistics", shown and changed in Support (ADR 0050).
    ///   `nil` hides the switch.
    public init(usageStatistics: AnalyticsConsentController?) {
        self.usageStatistics = usageStatistics
    }

    // MARK: - Private Variables

    private let usageStatistics: AnalyticsConsentController?
}

// MARK: - AboutViewsFactory

extension AboutViewsFactoryImpl: AboutViewsFactory {
    public func buildAboutView() -> AnyView {
        AnyView(AboutScreen(usageStatistics: usageStatistics))
    }

    public func buildOpenSourceLibrariesView() -> AnyView {
        AnyView(OpenSourceLibrariesScreen(libraries: OpenSourceLibraryCatalog.libraries()))
    }

    public func buildLicenseTextView(library: OpenSourceLibrary) -> AnyView {
        AnyView(
            LicenseTextScreen(
                library: library,
                text: OpenSourceLibraryCatalog.licenseText(for: library)
            )
        )
    }
}
