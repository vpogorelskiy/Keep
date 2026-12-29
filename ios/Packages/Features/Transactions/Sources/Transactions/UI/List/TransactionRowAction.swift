import Assets
import CoreUI
import SwiftUI

/// What a row of the list offers besides opening it: its swipes, and on Android also its long-press menu.
enum TransactionRowAction: Identifiable, Equatable {
    case confirm
    case favorite
    case copy
    case delete
    /// Deletes a recurring draft: its occurrence is skipped and isn't made again.
    case skip

    // MARK: - Public Variables

    var id: Self { self }

    var title: String {
        switch self {
        case .confirm: Strings.Common.confirm
        case .favorite: Strings.Transactions.swipeFavorite
        case .copy: Strings.Transactions.swipeCopy
        case .delete: Strings.Common.delete
        case .skip: Strings.Transactions.draftSkip
        }
    }

    var menuIcon: String {
        switch self {
        case .confirm: Icons.Transactions.swipeConfirm
        case .favorite: Icons.Transactions.swipeFavorite
        case .copy: Icons.Transactions.swipeCopy
        case .delete, .skip: Icons.Transactions.swipeDelete
        }
    }

    /// `nil`: the swipe shows the title.
    var swipeIcon: String? {
        self == .skip ? nil : menuIcon
    }

    var isDestructive: Bool {
        self == .delete || self == .skip
    }

    /// `nil`: the destructive role's own color.
    var tint: Color? {
        switch self {
        case .confirm, .favorite: AppColors.accent
        case .copy: AppColors.Text.secondary
        case .delete, .skip: nil
        }
    }

    var accessibilityIdentifier: String? {
        switch self {
        case .favorite: UITestIdentifiers.Transactions.swipeFavorite
        case .skip: UITestIdentifiers.Transactions.swipeSkip
        case .confirm, .copy, .delete: nil
        }
    }

    // MARK: - Public Methods

    /// The actions of a swipe to the right.
    ///
    /// - Parameter offersFavorite: Drafts never offer it: the favorite form reads saved transactions only (ADR 0037).
    static func leading(
        isDraft: Bool,
        offersFavorite: Bool = Constants.offersFavorite
    ) -> [TransactionRowAction] {
        if isDraft { return [.confirm] }
        return offersFavorite ? [.favorite] : []
    }

    /// The actions of a swipe to the left, from the row's edge inwards.
    static func trailing(
        isDraft: Bool,
        isRecurringDraft: Bool
    ) -> [TransactionRowAction] {
        guard isDraft else { return [.delete, .copy] }
        return isRecurringDraft ? [.skip] : [.delete]
    }

    func viewAction(rowId: String) -> TransactionSectionView.Action {
        switch self {
        case .confirm: .confirmDraft(id: rowId)
        case .favorite: .addFavorite(transactionId: rowId)
        case .copy: .copyTransaction(id: rowId)
        case .delete, .skip: .deleteTransaction(id: rowId)
        }
    }

    // MARK: - Constants

    enum Constants {
        // TODO(KEEP-145): offer it on Android once the favorite form is there.
        #if os(Android)
        static let offersFavorite = false
        #else
        static let offersFavorite = true
        #endif
    }
}
