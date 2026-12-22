import Foundation

public extension Icons {
    /// Budget tab, plan editor and category picker (app chrome only; categories keep their catalogue icons).
    enum Budgets {
        /// Toolbar: edit the plan.
        public static let editPlan = "pencil"
        /// "Plan your month" card.
        public static let planHero = "target"
        /// The Everything else line.
        public static let everythingElse = "square.grid.2x2"
        /// Editor: Add category row.
        public static let addCategory = "plus"
        /// Category picker: a selected / unselected row.
        public static let selected = "checkmark.circle.fill"
        public static let unselected = "circle"
        /// Editor: the red minus button on a category row.
        public static let deleteLine = "minus.circle.fill"
        /// Editor: remove a line through its context menu.
        public static let removeLine = "trash"
        /// Home: after "Plan your month" under the This month card.
        public static let planLinkChevron = "chevron.right"
    }
}
