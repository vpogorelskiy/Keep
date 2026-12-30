import Assets
import CoreUI
import SwiftUI

// MARK: - Transaction List Row

/// A row of the Transactions list.
///
/// It shows the category icon in a neutral circle, the title, a "Category · Account" subtitle and the
/// signed amount, red only for real problems and never for ordinary expenses. A split transaction
/// shows the split symbol in the primary text color. Drafts start their subtitle with where they come
/// from (↻ recurring, mic Siri). A recurring draft without a fixed amount shows "Any amount", and a
/// Siri draft still being interpreted shows the spoken text in quotes and no amount.
struct TransactionListRow: View {
    // MARK: - Public Variables

    let viewModel: TransactionRowViewModel
    let showsSeparator: Bool

    // MARK: - Public Methods

    var body: some View {
        MoneyRow(
            iconId: viewModel.categoryIcon,
            title: viewModel.displayTitle,
            subtitle: viewModel.listSubtitle,
            subtitleGlyph: viewModel.subtitleGlyph,
            trailing: trailing,
            kind: viewModel.moneyKind,
            iconTint: viewModel.isGroupTransaction ? AppColors.Text.primary : AppColors.Text.secondary,
            showsSeparator: showsSeparator
        )
    }

    // MARK: - Private Variables

    private var trailing: MoneyRow.Trailing? {
        if viewModel.hidesAmount { return nil }
        return viewModel.isAnyAmount
            ? .placeholder(Strings.Common.anyAmount)
            : .amount(viewModel.formattedMagnitude)
    }
}
