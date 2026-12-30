import AboutApi
import Foundation

/// Loads the bundled library list and license texts.
enum OpenSourceLibraryCatalog {
    // MARK: - Public Methods

    /// Libraries sorted by name; empty if the bundled list is missing or malformed.
    static func libraries(in bundle: Bundle = .module) -> [OpenSourceLibrary] {
        guard
            let url = bundle.url(forResource: Constants.listName, withExtension: Constants.listExtension),
            let data = try? Data(contentsOf: url),
            let libraries = try? JSONDecoder().decode([OpenSourceLibrary].self, from: data)
        else { return [] }
        return libraries.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// The full license text of `library`, or nil if it isn't bundled.
    static func licenseText(
        for library: OpenSourceLibrary,
        in bundle: Bundle = .module
    ) -> String? {
        guard let url = bundle.url(
            forResource: Constants.licensePrefix + library.id,
            withExtension: Constants.licenseExtension
        ) else { return nil }
        return (try? String(contentsOf: url, encoding: .utf8)).map(reflowed)
    }

    /// License files break lines at about 80 columns. Joins the lines of each paragraph so the text
    /// wraps to the screen; paragraphs stay separated by a blank line.
    static func reflowed(_ text: String) -> String {
        text.components(separatedBy: Constants.paragraphSeparator)
            .map { paragraph in
                paragraph.split(separator: "\n")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
            }
            .filter { !$0.isEmpty }
            .joined(separator: Constants.paragraphSeparator)
    }

    // MARK: - Constants

    private enum Constants {
        static let listName = "open-source-libraries"
        static let listExtension = "json"
        static let licensePrefix = "license-"
        static let licenseExtension = "txt"
        static let paragraphSeparator = "\n\n"
    }
}
