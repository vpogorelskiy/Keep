import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The app's name, version and icon, as the Settings header card and the About screen show them.
public struct AppInfo {
    // MARK: - Public Variables

    /// Display name, e.g. "Keep".
    public let name: String
    /// Version and build, e.g. "1.4 (212)".
    public let version: String
    public let icon: Image?

    // MARK: - Constructors

    public init(
        name: String,
        shortVersion: String,
        build: String,
        icon: Image? = nil
    ) {
        self.name = name
        version = build.isEmpty ? shortVersion : "\(shortVersion) (\(build))"
        self.icon = icon
    }

    /// Reads the name and version from Info.plist values (`bundle.infoDictionary`).
    public init(
        info: [String: Any],
        icon: Image? = nil
    ) {
        self.init(
            name: info[Constants.displayNameKey] as? String ?? info[Constants.bundleNameKey] as? String ?? "",
            shortVersion: info[Constants.shortVersionKey] as? String ?? "",
            build: info[Constants.buildKey] as? String ?? "",
            icon: icon
        )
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

public extension EnvironmentValues {
    /// The app's name, version and icon.
    ///
    /// iOS reads them from the main bundle. Android has no such bundle, so its root sets the value.
    var appInfo: AppInfo {
        get { self[AppInfoKey.self] }
        set { self[AppInfoKey.self] = newValue }
    }
}

private struct AppInfoKey: EnvironmentKey {
    static var defaultValue: AppInfo {
        let info = Bundle.main.infoDictionary ?? [:]
        #if canImport(UIKit)
        return AppInfo(info: info, icon: AppInfo.primaryIcon(info: info))
        #else
        return AppInfo(info: info)
        #endif
    }
}

#if canImport(UIKit)
// MARK: - Private Methods

private extension AppInfo {
    static func primaryIcon(info: [String: Any]) -> Image? {
        guard
            let icons = info[Constants.iconsKey] as? [String: Any],
            let primaryIcon = icons[Constants.primaryIconKey] as? [String: Any],
            let iconFiles = primaryIcon[Constants.iconFilesKey] as? [String],
            let iconName = iconFiles.last
        else { return nil }
        return UIImage(named: iconName).map(Image.init(uiImage:))
    }
}
#endif
