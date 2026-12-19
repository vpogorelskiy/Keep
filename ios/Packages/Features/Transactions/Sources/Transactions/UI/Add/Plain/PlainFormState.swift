import CoreDomain
import CoreUI
import Foundation

/// The amount section of a transfer currently edited by the digital keyboard.
enum AmountSection: Hashable {
    case from
    case to
}

/// Display state of the plain form: Expense, Income and Transfer.
struct PlainFormState {
    enum AmountType {
        case income(amount: AccountAmount, category: SelectionRowViewModel.State)
        case expense(amount: AccountAmount, category: SelectionRowViewModel.State)
        case transfer(from: AccountAmount, to: AccountAmount, selected: AmountSection)

        var transactionType: TransactionType {
            switch self {
            case .income: .income
            case .expense: .expense
            case .transfer: .transfer
            }
        }
    }

    /// The ↻ next to the date.
    struct RepeatButton: Equatable {
        /// Accent-tinted with the frequency while Repeat is on.
        let isOn: Bool
        /// "Monthly", "Every 2 weeks"; nil while off (the button shows only ↻).
        let title: String?
    }

    let amountType: AmountType
    /// Whether the split button is shown: Expense or Income, new transactions only.
    let isSplitAvailable: Bool
    /// Rate between a transfer's two currencies ("1 USD = 0.92 EUR"); nil for the same currency.
    let exchangeRateText: String?
    /// Whether the star is filled.
    ///
    /// It is when a favorite is picked or a new name entered with the star in this form. Saving then
    /// saves that favorite (ADR 0066).
    let isFavorite: Bool
    /// Expense or Income on Add, Edit and Copy. Nil hides ↻.
    let repeatButton: RepeatButton?
}
