import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import ExportApi
import SwiftUI

/// Every likely duplicate next to the transaction it matches, each with its own choice.
struct ImportDuplicatesScreen: View {
    // MARK: - Public Variables

    let viewModel: ImportFlowViewModel

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.sm) {
                Text(Strings.Export.duplicatesExplanation)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
                ForEach(viewModel.preview?.duplicates ?? []) { pair in
                    pairCard(pair)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Export.duplicatesTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier(UITestIdentifiers.Import.duplicatesScreen)
        .trackScreen(.importDuplicates)
    }

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods
private extension ImportDuplicatesScreen {
    func pairCard(_ pair: ImportDuplicatePair) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            side(heading: Strings.Export.inYourFile(row: pair.lineNumber), pair.fileTransaction, comparedWith: pair.existingTransaction)
            AppColors.separator
                .frame(height: Constants.separatorHeight)
            side(heading: Strings.Export.alreadyInApp, pair.existingTransaction, comparedWith: pair.fileTransaction)
            CapsuleSegmentedControl(
                selection: Binding(
                    get: { viewModel.isImported(pair) },
                    set: { viewModel.setImported($0, for: pair) }
                ),
                segments: [
                    .init(false, title: Strings.Export.skip),
                    .init(true, title: Strings.Export.importAction)
                ]
            )
            .padding(.top, Spacing.xxs)
            .accessibilityIdentifier(UITestIdentifiers.Import.pairChoice(row: pair.lineNumber))
        }
        .padding(Spacing.sm)
        .cardBackground(.raised)
    }

    func side(
        heading: String,
        _ transaction: ImportComparedTransaction,
        comparedWith other: ImportComparedTransaction
    ) -> some View {
        let titleDiffers = transaction.title != other.title
        return VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(heading)
                .font(AppFonts.footnoteEmphasized)
                .textCase(.uppercase)
                .foregroundStyle(AppColors.Text.secondary)
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(transaction.title ?? Strings.Export.noValue)
                    .font(titleDiffers ? AppFonts.bodyEmphasized : AppFonts.body)
                    .foregroundStyle(titleDiffers ? AppColors.accent : AppColors.Text.primary)
                    .lineLimit(1)
                Spacer(minLength: Spacing.xs)
                AmountText(amountText(transaction), kind: moneyKind(transaction.type), style: .row)
            }
            details(transaction, categoryDiffers: transaction.categoryName != other.categoryName)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    func details(_ transaction: ImportComparedTransaction, categoryDiffers: Bool) -> some View {
        let leading = [viewModel.formattedDay(transaction.date), transaction.accountName]
            .joined(separator: Strings.Export.listSeparator)
        if let category = transaction.categoryName {
            JoinedText(
                Text(leading + Strings.Export.listSeparator)
                    .font(AppFonts.footnote)
                    .foregroundColor(AppColors.Text.secondary),
                Text(category)
                    .font(categoryDiffers ? AppFonts.footnoteEmphasized : AppFonts.footnote)
                    .foregroundColor(categoryDiffers ? AppColors.accent : AppColors.Text.secondary)
            )
        } else {
            Text(leading)
                .font(AppFonts.footnote)
                .foregroundColor(AppColors.Text.secondary)
        }
    }

    func amountText(_ transaction: ImportComparedTransaction) -> String {
        CurrencyFormatter.format(amount: transaction.amount.decimal, currencyCode: transaction.currencyCode)
    }

    func moneyKind(_ type: TransactionType) -> MoneyKind {
        switch type {
        case .expense: .expense
        case .income: .income
        case .transfer: .transfer
        }
    }
}
