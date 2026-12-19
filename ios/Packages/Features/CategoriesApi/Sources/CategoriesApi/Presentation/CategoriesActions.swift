import CoreDomain
import CoreUI

/// The actions of the categories list.
public enum CategoriesActions: ViewAction {
    case addCategory(type: CategoryType)
    case selectCategory(id: String)
    case editCategory(id: String)

    public var id: String {
        switch self {
        case .selectCategory(let id): return "categorySelect-\(id)"
        case .editCategory(let id): return "categoryEdit-\(id)"
        case .addCategory(let type): return "category-add-\(type.rawValue)"
        }
    }
}

/// The pickers the category form opens.
public enum AddCategoryActions: ViewAction {
    case selectParent
    case selectIcon

    public var id: String {
        switch self {
        case .selectParent:
            return "categorySelectParent"
        case .selectIcon:
            return "categorySelectIcon"
        }
    }
}
