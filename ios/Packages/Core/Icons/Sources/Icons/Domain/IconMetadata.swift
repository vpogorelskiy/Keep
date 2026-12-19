import Foundation

/// The localized name and search keywords of one catalogue icon.
///
/// `name` doubles as the VoiceOver label. Keywords are lowercase base forms (singular, infinitive);
/// search and suggestions normalize diacritics at runtime.
public struct IconMetadata: Decodable, Equatable, Sendable {
    // MARK: - Public Variables

    public let name: String
    public let keywords: [String]

    // MARK: - Constructors

    public init(
        name: String,
        keywords: [String]
    ) {
        self.name = name
        self.keywords = keywords
    }
}
