import Assets
import Foundation

/// A section of the category icon catalogue, in catalogue order. The picker sets its own order per form.
///
/// Raw values match the section ids in `IconCatalog.json`.
public enum IconSection: String, CaseIterable, Decodable, Sendable {
    case food
    case household
    case transportation
    case shopping
    case healthBeauty = "health_beauty"
    case finance
    case activities
    case clothes
    case familyEducation = "family_education"
    case placesTravel = "places_travel"
    case petsAnimals = "pets_animals"
    case brands

    // MARK: - Public Variables

    /// Localized section title.
    public var title: String {
        switch self {
        case .food: Strings.IconCatalog.Section.food
        case .household: Strings.IconCatalog.Section.household
        case .transportation: Strings.IconCatalog.Section.transportation
        case .shopping: Strings.IconCatalog.Section.shopping
        case .healthBeauty: Strings.IconCatalog.Section.healthBeauty
        case .finance: Strings.IconCatalog.Section.finance
        case .activities: Strings.IconCatalog.Section.activities
        case .clothes: Strings.IconCatalog.Section.clothes
        case .familyEducation: Strings.IconCatalog.Section.familyEducation
        case .placesTravel: Strings.IconCatalog.Section.placesTravel
        case .petsAnimals: Strings.IconCatalog.Section.petsAnimals
        case .brands: Strings.IconCatalog.Section.brands
        }
    }
}
