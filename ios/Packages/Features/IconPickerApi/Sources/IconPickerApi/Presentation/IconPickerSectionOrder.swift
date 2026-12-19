import Icons

/// The order of the catalogue sections in the icon picker's grid and chips. It belongs to the form, so
/// each one leads with what it needs most; `IconCatalog` keeps the order of the generated data.
public enum IconPickerSectionOrder: Equatable, Sendable {
    /// Everyday spending first; Finance and Brands last.
    case category
    /// Finance and Brands first, then the rest in the category order.
    case account

    // MARK: - Public Variables

    public var sections: [IconSection] {
        switch self {
        case .category: Constants.everyday + Constants.money
        case .account: Constants.money + Constants.everyday
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let everyday: [IconSection] = [
            .food, .healthBeauty, .household, .shopping, .clothes,
            .petsAnimals, .familyEducation, .transportation, .activities, .placesTravel
        ]
        static let money: [IconSection] = [.finance, .brands]
    }
}
