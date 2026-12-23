import Foundation

public extension Icons {
    /// Budget tab, plan editor and category picker (app chrome only; categories keep their catalogue icons).
    enum Budgets {
        /// Toolbar: edit the plan.
        public static let editPlan = "glyph.pencil-simple"
        /// "Plan your month" card.
        public static let planHero = "glyph.target"
        /// The Everything else line.
        public static let everythingElse = "glyph.squares-four"
        /// Editor: Add category row.
        public static let addCategory = "glyph.plus"
        /// Category picker: a selected / unselected row.
        public static let selected = "glyph.check-circle.fill"
        public static let unselected = "glyph.circle"
        /// Editor: the red minus button on a category row.
        public static let deleteLine = "glyph.minus-circle.fill"
        /// Editor: remove a line through its context menu.
        public static let removeLine = "glyph.trash"
        /// Home: after "Plan your month" under the This month card.
        public static let planLinkChevron = "glyph.caret-right"
    }
}
