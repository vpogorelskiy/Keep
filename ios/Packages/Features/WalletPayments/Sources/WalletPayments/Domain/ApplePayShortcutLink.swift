import Foundation

/// The iCloud link to the Keep Apple Pay shortcut.
///
/// Each build (dev, beta, release) has its own, because the shortcut's action names the app's bundle ID. It is
/// the build setting `KEEP_APPLE_PAY_SHORTCUT_URL`, passed on by Info.plist as `KeepApplePayShortcutURL`.
/// Links are made with `scripts/apple-pay-shortcut/`.
public enum ApplePayShortcutLink {
    // MARK: - Public Methods

    /// `nil` when the bundle has no usable link (package tests, previews, a build not set up yet).
    public static func url(in bundle: Bundle) -> URL? {
        guard let text = bundle.object(forInfoDictionaryKey: Constants.infoKey) as? String,
              let url = URL(string: text.trimmingCharacters(in: .whitespaces)),
              url.scheme == Constants.scheme else { return nil }
        return url
    }

    // MARK: - Constants

    private enum Constants {
        static let infoKey = "KeepApplePayShortcutURL"
        static let scheme = "https"
    }
}
