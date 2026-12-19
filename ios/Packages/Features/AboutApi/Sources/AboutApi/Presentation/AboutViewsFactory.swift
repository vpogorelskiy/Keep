import SwiftUI

/// Builds the About feature's screens. The app's router attaches navigation for `AboutActions`.
public protocol AboutViewsFactory {
    /// The About screen: app details, support, legal links and acknowledgements.
    func buildAboutView() -> AnyView

    /// The list of open-source libraries linked into the app.
    func buildOpenSourceLibrariesView() -> AnyView

    /// The full license text of `library`.
    func buildLicenseTextView(library: OpenSourceLibrary) -> AnyView
}
