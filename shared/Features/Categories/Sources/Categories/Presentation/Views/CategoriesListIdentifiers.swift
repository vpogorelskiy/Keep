import CoreUI

/// Accessibility identifiers of a categories list. The deletion destination picker is pushed over the
/// Categories list, which stays in the accessibility tree, so its rows need identifiers of their own.
struct CategoriesListIdentifiers {
    // MARK: - Public Variables

    static let standard = CategoriesListIdentifiers(
        list: UITestIdentifiers.Categories.list,
        row: UITestIdentifiers.Categories.row(name:)
    )
    static let deletionDestination = CategoriesListIdentifiers(
        list: UITestIdentifiers.Categories.destinationList,
        row: UITestIdentifiers.Categories.destinationRow(name:)
    )

    let list: String
    let row: (String) -> String
}
