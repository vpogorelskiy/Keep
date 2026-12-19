import CoreUI

/// Screens pushed from the About screen, resolved by the app's router inside the Settings sheet.
public enum AboutActions: ViewAction {
    case openSourceLibraries
    case license(library: OpenSourceLibrary)

    // MARK: - Public Variables

    public var id: String {
        switch self {
        case .openSourceLibraries:
            Constants.openSourceLibrariesId
        case .license(let library):
            Constants.licensePrefix + library.id
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let openSourceLibrariesId = "openSourceLibraries"
        static let licensePrefix = "license-"
    }
}
