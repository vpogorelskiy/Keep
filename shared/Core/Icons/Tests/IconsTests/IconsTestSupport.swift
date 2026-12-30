import Foundation
@testable import Icons

/// Shared fixtures for the Icons tests.
enum IconsTestSupport {
    // MARK: - Public Variables

    /// SPM copies `Icons_Icons.bundle` next to the test bundle; JSON and xcassets live inside it.
    static let resourceBundle: Bundle = {
        let testBundle = Bundle(for: BundleToken.self)
        guard let url = testBundle.url(forResource: Constants.bundleName, withExtension: Constants.bundleExtension),
              let bundle = Bundle(url: url)
        else {
            fatalError("Icons_Icons.bundle not found next to IconsTests.xctest")
        }
        return bundle
    }()

    static let catalog = IconCatalog(bundle: resourceBundle)

    // MARK: - Private Variables

    private final class BundleToken {}

    // MARK: - Constants

    private enum Constants {
        static let bundleName = "Icons_Icons"
        static let bundleExtension = "bundle"
    }
}
