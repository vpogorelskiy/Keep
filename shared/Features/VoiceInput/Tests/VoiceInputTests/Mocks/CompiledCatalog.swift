import Foundation
@testable import VoiceInput

/// The module's translations as the app has them.
enum CompiledCatalog {
    /// Makes the catalog's translations readable. Every test class that reads a string calls it in `class func setUp()`:
    /// Foundation remembers a language it looked for and didn't find, also for the classes that run later.
    ///
    /// Xcode and the Android app's build compile `Localizable.xcstrings` into a table per language. The tests' build
    /// for Android only copies it, so there this writes the tables next to it.
    static func prepare() {
        #if os(Android)
        _ = tables
        #endif
    }

    // MARK: - Private Variables

    #if os(Android)
    private static let tables: Void = {
        do {
            try writeTables()
        } catch {
            fatalError("Can't compile the string catalog: \(error)")
        }
    }()
    #endif
}

// MARK: - Private Methods

#if os(Android)
private extension CompiledCatalog {
    struct Catalog: Decodable {
        let strings: [String: Entry]
    }

    struct Entry: Decodable {
        let localizations: [String: Localization]?
    }

    struct Localization: Decodable {
        /// `nil` for plurals, which no test reads.
        let stringUnit: Unit?
    }

    struct Unit: Decodable {
        let value: String
    }

    static func writeTables() throws {
        // The module's `Bundle.module`; `Bundle` alone is Skip's class.
        let folder = Foundation.Bundle.module.bundleURL
        let data = try Data(contentsOf: folder.appendingPathComponent("Localizable.xcstrings"))
        var tables: [String: [String: String]] = [:]
        for (key, entry) in try JSONDecoder().decode(Catalog.self, from: data).strings {
            for (language, localization) in entry.localizations ?? [:] {
                tables[language, default: [:]][key] = localization.stringUnit?.value
            }
        }
        for (language, table) in tables {
            let languageFolder = folder.appendingPathComponent("\(language).lproj")
            try FileManager.default.createDirectory(at: languageFolder, withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: table, format: .xml, options: 0)
                .write(to: languageFolder.appendingPathComponent("Localizable.strings"))
        }
    }
}
#endif
