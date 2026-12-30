import Assets
import Foundation

public extension Strings {
    /// Localized strings of the icon picker sheet.
    enum IconPicker {
        public static let title = String(
            localized: "iconpicker.title",
            defaultValue: "Choose Icon",
            bundle: .module
        )

        public static let searchPlaceholder = String(
            localized: "iconpicker.search_placeholder",
            defaultValue: "Search icons",
            bundle: .module
        )

        public static let searchClear = String(
            localized: "iconpicker.search_clear",
            defaultValue: "Clear search",
            bundle: .module
        )

        public static let suggested = String(
            localized: "iconpicker.suggested",
            defaultValue: "Suggested",
            bundle: .module
        )

        public static let recentlyUsed = String(
            localized: "iconpicker.recently_used",
            defaultValue: "Recently used",
            bundle: .module
        )

        /// "15 results": the header above the search results.
        public static func results(_ count: Int) -> String {
            let format = String(
                localized: "iconpicker.results",
                defaultValue: "%lld results",
                bundle: .module
            )
            return String.localizedStringWithFormat(format, count)
        }

        /// "No icons for “xyz”": the empty search result.
        public static func noResults(_ query: String) -> String {
            let format = String(
                localized: "iconpicker.no_results",
                defaultValue: "No icons for “%@”",
                bundle: .module
            )
            return String(format: format, query)
        }
    }
}
