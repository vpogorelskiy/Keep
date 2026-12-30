import CoreDomain
import CoreUI
import Foundation

/// Display state of the split section on the Add Transaction sheet.
public struct SplitViewState {
    public struct Row: Identifiable {
        public let id: String
        public let iconId: String?
        public let title: String
        /// Formatted magnitude ("$62.40"); the sign comes from `kind`.
        public let amountText: String
    }

    /// The remainder row under the category rows.
    public enum Balance {
        case balanced
        case remaining(amountText: String)
        case over(overByText: String, newTotalText: String)
    }

    /// Amount of the receipt total as typed ("120.00"), for the amount card.
    public let totalValue: String
    public let account: SelectionRowViewModel.State
    public let currency: String
    /// Header progress, "$95.40 of $120.00".
    public let progressText: String
    public let isOver: Bool
    public let rows: [Row]
    public let balance: Balance
    /// Expense rows show "−", income rows "+".
    public let kind: MoneyKind
    public let input: SplitInputViewState?
}

/// Display state of the short sheet for the split's input in progress (Receipt Total, Add or Edit
/// Category, or the remainder's category picker).
public struct SplitInputViewState: Identifiable {
    public enum Kind: Equatable {
        case total
        case part(isEditing: Bool)
        case remainderCategory
    }

    public let kind: Kind
    public let title: String
    public let amountValue: String
    public let currency: String
    /// "$6.60 left to split", "$95.40 assigned to categories".
    public let hint: String?
    public let isHintNegative: Bool
    public let category: SelectionRowViewModel.State
    public let categoryType: CategoryType
    public let confirmTitle: String
    public let isConfirmEnabled: Bool

    public var id: String {
        switch kind {
        case .total: "total"
        case .part: "part"
        case .remainderCategory: "remainderCategory"
        }
    }
}
