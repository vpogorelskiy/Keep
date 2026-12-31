/// What a row dropped in the reorder list moves: a whole section, or a subcategory within its section.
///
/// A list that shows the sections as one run of rows can drop a row anywhere. A category lands between the
/// sections closest to the drop, and a subcategory never leaves its section.
enum CategoryRowMove: Equatable {
    /// The indices of ``CategoriesViewModel/moveSection(from:to:)``.
    case section(from: Int, to: Int)
    /// The arguments of ``CategoriesViewModel/moveChild(sectionId:from:to:)``.
    case child(sectionId: String, from: Int, to: Int)

    // MARK: - Constructors

    /// Returns `nil` when the drop changes nothing.
    ///
    /// - Parameters:
    ///   - sections: The sections the list shows, each with all its rows.
    ///   - source: The dragged row's index among all the rows.
    ///   - destination: The index the row is inserted at, counted before it is taken out, as `onMove` gives it.
    init?(
        sections: [CategorySectionViewModel],
        source: Int,
        destination: Int
    ) {
        var start = 0
        for (sectionIndex, section) in sections.enumerated() {
            let end = start + section.rows.count
            defer { start = end }
            guard (start..<end).contains(source) else { continue }
            if source == start {
                self.init(sections: sections, sectionIndex: sectionIndex, destination: destination)
            } else {
                let from = source - start - 1
                // Inserting right after the row leaves it where it is, so a later place is one less without it.
                let target = destination > source ? destination - 1 : destination
                let to = min(max(target - start - 1, 0), section.children.count - 1)
                guard to != from else { return nil }
                self = .child(sectionId: section.id, from: from, to: to)
            }
            return
        }
        return nil
    }

    private init?(
        sections: [CategorySectionViewModel],
        sectionIndex: Int,
        destination: Int
    ) {
        var start = 0
        var sectionsBefore = 0
        for (index, section) in sections.enumerated() {
            // The sections whose category is above the drop come first.
            if index != sectionIndex, start < destination {
                sectionsBefore += 1
            }
            start += section.rows.count
        }
        guard sectionsBefore != sectionIndex else { return nil }
        self = .section(from: sectionIndex, to: sectionsBefore)
    }
}
