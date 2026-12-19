import Analytics
import Assets
import CoreUI
import ExportApi
import SwiftUI

/// Review, then Importing, then Result, on one pushed screen. Nothing is written until the user
/// confirms. Back is hidden from Importing onward, and swipe-to-dismiss is off while importing.
struct ImportReviewScreen: View {
    // MARK: - Public Variables

    @ObservedObject var viewModel: ImportFlowViewModel

    // MARK: - UI Structure

    var body: some View {
        Group {
            switch viewModel.phase {
            case .review:
                review
            case .importing:
                ImportProgressContent(viewModel: viewModel)
            case .result:
                ImportResultContent(viewModel: viewModel)
            }
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.phase != .review)
        .interactiveDismissDisabled(viewModel.phase == .importing)
        .navigationDestination(isPresented: $viewModel.showsDuplicates) {
            ImportDuplicatesScreen(viewModel: viewModel)
        }
        .navigationDestination(isPresented: $viewModel.showsIssues) {
            ImportIssuesScreen(viewModel: viewModel)
        }
    }

    private var title: String {
        switch viewModel.phase {
        case .review: Strings.Export.reviewTitle
        case .importing: Strings.Export.importingTitle
        case .result: Strings.Export.resultTitle
        }
    }

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                fileCard
                newItemsSection
                duplicatesSection
                problemsRow
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .toast($viewModel.toast)
        .accessibilityIdentifier(UITestIdentifiers.Import.reviewScreen)
        .safeAreaInset(edge: .bottom) { pinnedAction }
        .trackScreen(.importReview)
    }

    private var fileCard: some View {
        HStack(spacing: Spacing.sm) {
            ImportIconBadge(systemImage: Icons.Export.file, style: .accent)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(viewModel.preview?.fileName ?? "")
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    .lineLimit(1)
                Text(viewModel.fileDetails)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.sm)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.Import.fileCard)
    }

    @ViewBuilder private var newItemsSection: some View {
        if let preview = viewModel.preview, !preview.newAccounts.isEmpty || !preview.newCategories.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Export.newItemsHeader)
                if !preview.newAccounts.isEmpty {
                    newItemCard(
                        title: Strings.Export.newAccounts(count: preview.newAccounts.count),
                        names: preview.newAccounts,
                        systemImage: Icons.Export.newAccounts,
                        isOn: $viewModel.options.createAccounts,
                        skippedRows: preview.rowsUsingNewAccounts,
                        identifier: UITestIdentifiers.Import.newAccountsToggle
                    )
                }
                if !preview.newCategories.isEmpty {
                    newItemCard(
                        title: Strings.Export.newCategories(count: preview.newCategories.count),
                        names: preview.newCategories,
                        systemImage: Icons.Export.newCategories,
                        isOn: $viewModel.options.createCategories,
                        skippedRows: preview.rowsUsingNewCategories,
                        identifier: UITestIdentifiers.Import.newCategoriesToggle
                    )
                }
            }
        }
    }

    @ViewBuilder private var duplicatesSection: some View {
        if let preview = viewModel.preview, !preview.duplicates.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Export.duplicatesHeader)
                duplicatesCard(count: preview.duplicates.count)
                if viewModel.duplicateChoice == nil {
                    Text(Strings.Export.mixedDuplicates(
                        imported: viewModel.mixedDuplicatesCounts.imported,
                        skipped: viewModel.mixedDuplicatesCounts.skipped
                    ))
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
                }
            }
        }
    }

    @ViewBuilder private var problemsRow: some View {
        if let count = viewModel.preview?.issues.count, count > 0 {
            Button {
                viewModel.showsIssues = true
            } label: {
                ImportWarningRow(title: Strings.Export.rowsCantImport(count: count))
                    .cardBackground(.raised)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Import.problemsRow)
        }
    }

    private var pinnedAction: some View {
        PrimaryActionButton(
            Strings.Export.importButton(count: viewModel.importableRowCount),
            isEnabled: viewModel.importableRowCount > 0
        ) {
            viewModel.startImport()
        }
        .accessibilityIdentifier(UITestIdentifiers.Import.importButton)
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.xs)
    }

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods
private extension ImportReviewScreen {
    // swiftlint:disable:next function_parameter_count
    func newItemCard(
        title: String,
        names: [String],
        systemImage: String,
        isOn: Binding<Bool>,
        skippedRows: Int,
        identifier: String
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                ImportIconBadge(systemImage: systemImage, style: .accent)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(names.joined(separator: Strings.Export.listSeparator))
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: Spacing.xs)
                Toggle(title, isOn: isOn)
                    .labelsHidden()
                    .tint(AppColors.accent)
                    .accessibilityIdentifier(identifier)
            }
            .padding(Spacing.sm)
            .cardBackground(.raised)
            if !isOn.wrappedValue {
                Text(Strings.Export.rowsWillBeSkipped(count: skippedRows))
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .padding(.horizontal, Spacing.md)
            }
        }
    }

    func duplicatesCard(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(Strings.Export.duplicatesFound(count: count))
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.primary)
                CapsuleSegmentedControl(
                    selection: Binding(
                        get: { viewModel.duplicateChoice },
                        set: { viewModel.setDuplicateChoice($0) }
                    ),
                    segments: [
                        .init(ImportDuplicateChoice?.some(.skip), title: Strings.Export.skip),
                        .init(ImportDuplicateChoice?.some(.importAnyway), title: Strings.Export.importAnyway)
                    ]
                )
                .accessibilityIdentifier(UITestIdentifiers.Import.duplicatesChoice)
            }
            .padding(Spacing.sm)
            Button {
                viewModel.showsDuplicates = true
            } label: {
                FormRow(Strings.Export.reviewDuplicates(count: count))
                    .overlay(alignment: .top) {
                        AppColors.separator
                            .frame(height: Constants.separatorHeight)
                            .padding(.leading, Spacing.md)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Import.reviewDuplicatesRow)
        }
        .cardBackground(.raised)
    }
}

/// A navigation row with a neutral badge and a warning symbol.
struct ImportWarningRow: View {
    // MARK: - Public Variables

    let title: String

    // MARK: - UI Structure

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ImportIconBadge(systemImage: Icons.Export.warning, style: .warning)
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
            Spacer(minLength: Spacing.xs)
            Image(systemName: Icons.Export.chevron)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.Text.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.sm)
        .frame(minHeight: Size.touchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// One determinate bar and Cancel, while the import writes.
private struct ImportProgressContent: View {
    // MARK: - Public Variables

    @ObservedObject var viewModel: ImportFlowViewModel

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.sm) {
            Spacer()
            Text(countText)
                .font(AppFonts.amountTitle)
                .foregroundStyle(AppColors.Text.primary)
                .accessibilityIdentifier(UITestIdentifiers.Import.progressCount)
            ProgressView(value: Double(viewModel.progress.current), total: Double(max(viewModel.progress.total, 1)))
                .tint(AppColors.accent)
                .accessibilityLabel(Strings.Export.importingTitle)
                .accessibilityValue(countText)
                .padding(.horizontal, Spacing.md)
            Text(Strings.Export.progressNote)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(.horizontal, Spacing.md)
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(UITestIdentifiers.Import.progressScreen)
        .safeAreaInset(edge: .bottom) {
            PrimaryActionButton(
                viewModel.isCancelling ? Strings.Export.cancelling : Strings.Common.cancel,
                role: .neutral,
                isEnabled: !viewModel.isCancelling
            ) {
                viewModel.cancelImport()
            }
            .accessibilityIdentifier(UITestIdentifiers.Import.cancelButton)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.xs)
        }
        .trackScreen(.importProgress)
    }

    private var countText: String {
        Strings.Export.progressCount(current: viewModel.progress.current, total: viewModel.progress.total)
    }
}

/// What the import did, with the way to any rows it couldn't import.
private struct ImportResultContent: View {
    // MARK: - Public Variables

    @ObservedObject var viewModel: ImportFlowViewModel

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xs) {
                Image(systemName: Icons.Export.success)
                    .font(AppFonts.title)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Constants.badgeSize, height: Constants.badgeSize)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)
                Text(Strings.Export.transactionsAdded(count: viewModel.result?.imported ?? 0))
                    .font(AppFonts.title1Emphasized)
                    .foregroundStyle(AppColors.Text.primary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier(UITestIdentifiers.Import.resultTitle)
                Text(Strings.Export.fromFile(viewModel.preview?.fileName ?? ""))
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
                    .lineLimit(1)
                summary
                    .padding(.top, Spacing.md)
                if viewModel.result?.hasLeftovers == true {
                    Text(Strings.Export.rollbackIncomplete)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Money.negative)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Spacing.md)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .accessibilityIdentifier(UITestIdentifiers.Import.resultScreen)
        .safeAreaInset(edge: .bottom) {
            PrimaryActionButton(Strings.Common.done) {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { viewModel.finish() }
            }
            .accessibilityIdentifier(UITestIdentifiers.Import.doneButton)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.xs)
        }
        .trackScreen(.importResult)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.Export.summaryHeader)
            VStack(spacing: 0) {
                ForEach(rows, id: \.title) { row in
                    FormRow(row.title, value: row.value.formatted(), accessory: .none, showsSeparator: row.showsSeparator)
                }
                if issueCount > 0 {
                    Button {
                        viewModel.showsIssues = true
                    } label: {
                        FormRow(Strings.Export.couldNotImport, value: issueCount.formatted())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(UITestIdentifiers.Import.resultIssuesRow)
                }
            }
            .cardBackground(.raised)
        }
    }

    private var issueCount: Int {
        viewModel.result?.issues.count ?? 0
    }

    private var rows: [SummaryRow] {
        guard let result = viewModel.result else { return [] }
        var rows = [SummaryRow(title: Strings.Export.added, value: result.imported, showsSeparator: true)]
        if result.skippedDuplicates > 0 {
            rows.append(SummaryRow(title: Strings.Export.skippedDuplicates, value: result.skippedDuplicates, showsSeparator: true))
        }
        if result.skippedMissingItems > 0 {
            rows.append(SummaryRow(title: Strings.Export.skippedMissingItems, value: result.skippedMissingItems, showsSeparator: true))
        }
        if issueCount == 0 {
            rows[rows.count - 1].showsSeparator = false
        }
        return rows
    }

    private struct SummaryRow {
        let title: String
        let value: Int
        var showsSeparator: Bool
    }

    // MARK: - Constants

    private enum Constants {
        static let badgeSize: CGFloat = 72
    }
}
