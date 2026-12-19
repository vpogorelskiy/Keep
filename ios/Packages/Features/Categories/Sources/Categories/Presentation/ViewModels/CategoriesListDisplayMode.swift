import CoreDomain
import Foundation

/// How the categories list filters rows. Selection lists offer no Add; their shortcut type is only stored.
public enum CategoriesListDisplayMode: Equatable {
    /// Main Categories tab: user picks income vs expense; list filters accordingly.
    case manage
    /// Embedded picker (transaction, favorite, the destination of a deletion). `excludedIds` are
    /// hidden together with all their subcategories.
    case selection(filter: CategoryType?, newCategoryShortcutType: CategoryType, excludedIds: Set<String> = [])
}
