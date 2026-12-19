import Foundation

/// Catalogue icon ids used as defaults and fallbacks for user data (categories, transactions, favorites).
///
/// Account type icons live with the types, in `AccountType.iconId` (AccountsApi). Render them with `CatalogOrSystemIcon` / `CategoryIconView`.
///
/// App chrome (tab bar, toolbars, settings, about, menus, empty states) uses SF Symbols from `Icons.*`
/// in Assets, rendered with `Image(systemName:)`. Don't mix the two: many SF Symbol names (`folder`,
/// `wallet`, `car`, `house`, `gift`, …) are also catalogue ids, and `CatalogOrSystemIcon` prefers the
/// catalogue image. See ADR 0021.
public enum CatalogIconID {
    /// A category without an icon, and the preselected icon of a new category.
    public static let category = "folder"
}
