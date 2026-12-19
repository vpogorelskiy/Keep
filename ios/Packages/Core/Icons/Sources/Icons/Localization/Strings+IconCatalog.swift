import Assets
import Foundation

public extension Strings {
    /// Localized strings of the category icon catalogue.
    enum IconCatalog {
        /// Section titles of the icon picker.
        public enum Section {
            public static let food = String(
                localized: "iconcatalog.section.food",
                defaultValue: "Food",
                bundle: .module
            )

            public static let household = String(
                localized: "iconcatalog.section.household",
                defaultValue: "Household",
                bundle: .module
            )

            public static let transportation = String(
                localized: "iconcatalog.section.transportation",
                defaultValue: "Transportation",
                bundle: .module
            )

            public static let shopping = String(
                localized: "iconcatalog.section.shopping",
                defaultValue: "Shopping",
                bundle: .module
            )

            public static let healthBeauty = String(
                localized: "iconcatalog.section.health_beauty",
                defaultValue: "Health & Beauty",
                bundle: .module
            )

            public static let finance = String(
                localized: "iconcatalog.section.finance",
                defaultValue: "Finance",
                bundle: .module
            )

            public static let activities = String(
                localized: "iconcatalog.section.activities",
                defaultValue: "Activities",
                bundle: .module
            )

            public static let clothes = String(
                localized: "iconcatalog.section.clothes",
                defaultValue: "Clothes",
                bundle: .module
            )

            public static let familyEducation = String(
                localized: "iconcatalog.section.family_education",
                defaultValue: "Family & Education",
                bundle: .module
            )

            public static let placesTravel = String(
                localized: "iconcatalog.section.places_travel",
                defaultValue: "Places & Travel",
                bundle: .module
            )

            public static let petsAnimals = String(
                localized: "iconcatalog.section.pets_animals",
                defaultValue: "Pets & Animals",
                bundle: .module
            )

            public static let brands = String(
                localized: "iconcatalog.section.brands",
                defaultValue: "Brands",
                bundle: .module
            )
        }
    }
}
