import Foundation
import Icons

/// What the icon picker sheet needs from the form that opens it.
public struct IconPickerRequest: Equatable {
    // MARK: - Public Variables

    /// The form's icon: selected on open; ✓ stays disabled until another icon is selected.
    public let currentIconId: String
    /// The category or account name, shown in the preview card and used for suggestions.
    public let name: String
    /// Used for suggestions while `name` is empty: the parent category's name, or the account type.
    public let suggestionFallbackName: String?
    /// Shown under the name in the preview card: the parent category, or the account type.
    public let subtitle: String?
    /// Parent, income flag and siblings for the suggestions.
    public let suggestionContext: IconSuggestionContext
    /// Recently used icons, newest first.
    public let recentIconIds: [String]
    /// The order of the catalogue sections in the grid and the chips.
    public let sectionOrder: IconPickerSectionOrder
    /// The language of icon names and keywords; the app's UI language by default.
    public let language: String

    /// The text suggestions match: `name`, or `suggestionFallbackName` while `name` is empty.
    public var suggestionName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? suggestionFallbackName ?? "" : name
    }

    // MARK: - Constructors

    public init(
        currentIconId: String,
        name: String,
        subtitle: String? = nil,
        suggestionFallbackName: String? = nil,
        suggestionContext: IconSuggestionContext = IconSuggestionContext(),
        recentIconIds: [String] = [],
        sectionOrder: IconPickerSectionOrder = .category,
        language: String = IconCatalog.appLanguage
    ) {
        self.currentIconId = currentIconId
        self.name = name
        self.subtitle = subtitle
        self.suggestionFallbackName = suggestionFallbackName
        self.suggestionContext = suggestionContext
        self.recentIconIds = recentIconIds
        self.sectionOrder = sectionOrder
        self.language = language
    }
}

// MARK: - Identifiable

extension IconPickerRequest: Identifiable {
    public var id: String {
        currentIconId
    }
}
