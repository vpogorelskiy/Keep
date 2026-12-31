import Foundation

/// The donation tiers, in the donation sheet's order. The IDs say "tip", like the UI (ADR 0045).
///
/// A tier's product ID is the build's prefix, a dot and the tier: `KEEP_TIP_PRODUCT_PREFIX`
/// (`Config/*.xcconfig`), which Info.plist passes on as `KeepTipProductPrefix` (ADR 0060). The Beta app
/// has its own App Store Connect app, so its own prefix; Debug and Release use the production one, which
/// the `Products.storekit` test configuration lists.
public enum DonationProductId: String, CaseIterable, Sendable {
    case one = "1"
    case ten = "10"
    case twentyFive = "25"

    // MARK: - Constructors

    /// The tier a store product sells, or nil for a product of another prefix or tier.
    public init?(
        productId: String,
        prefix: String
    ) {
        guard let tier = Self.allCases.first(where: { $0.productId(prefix: prefix) == productId }) else { return nil }
        self = tier
    }

    // MARK: - Public Methods

    /// The bundle's `KeepTipProductPrefix`, or nil when it has no usable one (a build mistake, or the
    /// bundle of a package test).
    public static func productPrefix(in bundle: Bundle) -> String? {
        guard let prefix = bundle.object(forInfoDictionaryKey: Constants.productPrefixKey) as? String,
              !prefix.isEmpty, !prefix.contains(Constants.buildSettingOpening) else {
            return nil
        }
        return prefix
    }

    public func productId(prefix: String) -> String {
        prefix + Constants.separator + rawValue
    }

    // MARK: - Constants

    private enum Constants {
        static let productPrefixKey = "KeepTipProductPrefix"
        static let buildSettingOpening = "$("
        static let separator = "."
    }
}
