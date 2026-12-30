import Foundation

/// The app's iCloud Documents container, by identifier.
///
/// It is `KEEP_ICLOUD_CONTAINER` in `Config/Shared.xcconfig`, which the entitlements use and Info.plist
/// passes on as `KeepICloudContainer` (ADR 0060). It must exist under **Identifiers → iCloud Containers**.
public enum AutomergeICloudConfiguration {
    // MARK: - Public Variables

    /// The main bundle's container, or `nil` when it names none.
    ///
    /// That is a build mistake or a package test. iCloud Drive then counts as unavailable.
    public static let containerIdentifier = containerIdentifier(in: .main)

    // MARK: - Public Methods

    /// Returns the iCloud container that `bundle` names, or `nil` when it names none.
    public static func containerIdentifier(in bundle: Bundle) -> String? {
        bundle.buildSettingValue(forKey: Constants.containerKey)
    }

    // MARK: - Constants

    private enum Constants {
        static let containerKey = "KeepICloudContainer"
    }
}
