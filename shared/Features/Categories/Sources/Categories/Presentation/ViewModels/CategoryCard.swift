import Foundation

/// The sections drawn on one card: a category with its subcategories, or a run of categories without any.
struct CategoryCard: Identifiable, Equatable {
    // MARK: - Public Variables

    private(set) var sections: [CategorySectionViewModel]

    var id: String { sections.first?.id ?? "" }

    // MARK: - Public Methods

    static func cards(of sections: [CategorySectionViewModel]) -> [CategoryCard] {
        var cards: [CategoryCard] = []
        for section in sections {
            if section.children.isEmpty, cards.last?.sections.last?.children.isEmpty == true {
                cards[cards.count - 1].sections.append(section)
            } else {
                cards.append(CategoryCard(sections: [section]))
            }
        }
        return cards
    }
}
