import Foundation

/// The app's short name, kept with the other app constants (`AppLinks`, the support address in About).
///
/// Localized strings never hold the name. They hold `AppConstants.nameToken`, and the `Strings`
/// accessors that read them call `resolvingAppName()`, so renaming the app touches this one value.
/// The strings the system reads without running our code can't use the token: `CFBundleDisplayName`
/// (the `INFOPLIST_KEY_CFBundleDisplayName` build setting), `NSFaceIDUsageDescription` and the App
/// Intent text `walletPayment.intent.description`. They hold the literal name, and a unit test of the
/// app keeps all of them equal to `name`.
public enum AppConstants {
    /// The name under the icon and in the UI. The App Store name adds a subtitle ("Keep: Family Budget").
    public static let name = "Keep"
    /// What a catalog string holds where the app's name goes. Kept clear of `%` so it never meets
    /// the format specifiers.
    public static let nameToken = "{appName}"
}

public extension String {
    /// Replaces every `AppConstants.nameToken` with `AppConstants.name`. Call it on the localized
    /// format before `String(format:)`, so a name can't be taken for a format specifier.
    func resolvingAppName() -> String {
        replacingOccurrences(of: AppConstants.nameToken, with: AppConstants.name)
    }
}
