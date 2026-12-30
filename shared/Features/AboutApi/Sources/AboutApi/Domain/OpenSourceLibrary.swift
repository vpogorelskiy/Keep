import Foundation

/// A third-party library linked into the app, listed on the Open-source libraries screen.
///
/// The list lives in the About package's `Resources/Licenses/open-source-libraries.json`; each
/// library's license is bundled verbatim as `license-<id>.txt` next to it. Update both when a
/// dependency is added or removed (`Package.resolved` of the workspace lists them).
public struct OpenSourceLibrary: Decodable, Hashable, Identifiable {
    // MARK: - Public Variables

    public let id: String
    public let name: String
    /// License name(s) as shown in the list, e.g. "MIT License".
    public let license: String
    public let url: URL
}
