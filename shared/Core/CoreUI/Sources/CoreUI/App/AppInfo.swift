#if canImport(UIKit)
import UIKit

/// The app's name, version and icon, as the Settings header card and the About screen show them.
public struct AppInfo {
    // MARK: - Public Variables

    /// Display name, e.g. "Keep".
    public let name: String
    /// Version and build, e.g. "1.4 (212)".
    public let version: String
    public let icon: UIImage?

    public static var current: AppInfo {
        AppInfo(bundle: .main)
    }

    // MARK: - Constructors

    public init(bundle: Bundle) {
        let info = bundle.infoDictionary ?? [:]
        self.init(info: info, icon: Self.primaryIcon(info: info))
    }

    /// Reads the name and version from Info.plist values (`bundle.infoDictionary`).
    public init(
        info: [String: Any],
        icon: UIImage? = nil
    ) {
        name = info[Constants.displayNameKey] as? String
            ?? info[Constants.bundleNameKey] as? String
            ?? ""
        let shortVersion = info[Constants.shortVersionKey] as? String ?? ""
        let build = info[Constants.buildKey] as? String ?? ""
        version = build.isEmpty ? shortVersion : "\(shortVersion) (\(build))"
        self.icon = icon
    }

    // MARK: - Constants

    private enum Constants {
        static let displayNameKey = "CFBundleDisplayName"
        static let bundleNameKey = "CFBundleName"
        static let shortVersionKey = "CFBundleShortVersionString"
        static let buildKey = "CFBundleVersion"
        static let iconsKey = "CFBundleIcons"
        static let primaryIconKey = "CFBundlePrimaryIcon"
        static let iconFilesKey = "CFBundleIconFiles"
    }
}

// MARK: - Private Methods

private extension AppInfo {
    static func primaryIcon(info: [String: Any]) -> UIImage? {
        guard
            let icons = info[Constants.iconsKey] as? [String: Any],
            let primaryIcon = icons[Constants.primaryIconKey] as? [String: Any],
            let iconFiles = primaryIcon[Constants.iconFilesKey] as? [String],
            let iconName = iconFiles.last
        else { return nil }
        return UIImage(named: iconName)
    }
}
#endif
