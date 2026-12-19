import Foundation

/// Whether this build offers tips at all.
///
/// The switch is `KEEP_TIPS_ENABLED` in `Config/*.xcconfig`, which Info.plist passes on as `KeepTipsEnabled`.
/// Release 1.0 ships with it off, because the tip products can't be submitted yet. With it off, Support Keep
/// and the support card are hidden (ADR 0045, addendum of 2026-12-14).
public enum DonationAvailability {
    // MARK: - Public Methods

    /// The bundle's `KeepTipsEnabled`: `true` for `YES`, `false` for `NO`.
    ///
    /// It is `nil` when the bundle has no usable value, which is a build mistake or the bundle of a package test.
    public static func isEnabled(in bundle: Bundle) -> Bool? {
        switch bundle.object(forInfoDictionaryKey: Constants.key) as? String {
        case Constants.yes: true
        case Constants.no: false
        default: nil
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let key = "KeepTipsEnabled"
        static let yes = "YES"
        static let no = "NO"
    }
}
