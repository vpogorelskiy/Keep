import Analytics
import Assets
import BudgetsApi
import CoreDomain
import CoreUI
import SwiftUI

/// The plan editor sheet (Penpot "Edit Budget / …"). Amounts open a keypad sheet, as on Split.
struct BudgetPlanEditorScreen: View {
    // MARK: - Constructors

    init(viewModel: BudgetPlanEditorViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                incomeCard
                summaryCard
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    SectionHeader(
                        Strings.BudgetEditor.sectionPlannedSpending,
                        trailing: money(viewModel.plannedSpending)
                    )
                    linesCard
                    Text(footer)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                        .padding(.horizontal, Spacing.md)
                }
                if viewModel.hasExistingPlan {
                    deleteButton
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xl)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.BudgetEditor.editorTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ConfirmButton(accessibilityLabel: Strings.Common.save, isEnabled: viewModel.canSave) {
                    Task { await viewModel.save() }
                }
                .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.saveButton)
            }
        }
        .sheet(item: $viewModel.amountInput) { input in
            BudgetAmountSheet(
                input: input,
                currencyCode: viewModel.currencyCode,
                onKey: viewModel.pressKey,
                onConfirm: viewModel.confirmAmount,
                onClose: { viewModel.amountInput = nil }
            )
        }
        .confirmationDialog(
            Strings.BudgetEditor.deletePlanTitle,
            isPresented: $viewModel.isDeleteConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button(Strings.BudgetEditor.deletePlan, role: .destructive) {
                analytics.track(.alertActionTapped(alertId: Constants.deleteAlertId, action: .delete))
                Task { await viewModel.deletePlan() }
            }
        } message: {
            Text(Strings.BudgetEditor.deletePlanMessage)
        }
        .alert(
            Strings.Common.error,
            isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
        ) {
            Button(Strings.Common.ok) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .onChange(of: viewModel.isFinished) { _, finished in
            if finished { actionHandler.handle(BudgetsActions.closeEditor) }
        }
        .task {
            await viewModel.load()
        }
        .trackScreen(.budgetEditor)
    }

    private var incomeCard: some View {
        Button {
            viewModel.beginEditing(lineId: viewModel.income.id)
        } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(Strings.BudgetEditor.expectedIncome)
                    .font(AppFonts.subheadline)
                    .foregroundStyle(AppColors.Text.secondary)
                AmountValueView(
                    value: BudgetAmountText.input(viewModel.income.amount, currencyCode: viewModel.currencyCode),
                    currency: viewModel.currencyCode
                )
            }
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground(.raised)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.incomeField)
    }

    private var summaryCard: some View {
        let shares = viewModel.barShares
        let isOver = viewModel.isOverPlanned
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(isOver ? Strings.BudgetEditor.overPlanned : Strings.BudgetEditor.savings)
                    .font(AppFonts.headline)
                    .foregroundStyle(isOver ? AppColors.Money.negative : AppColors.Text.primary)
                Spacer(minLength: Spacing.xs)
                Text(money(viewModel.savings))
                    .font(AppFonts.amountRow)
                    .foregroundStyle(isOver ? AppColors.Money.negative : AppColors.Money.income)
            }
            GeometryReader { proxy in
                HStack(spacing: Constants.segmentGap) {
                    segment(shares.categories, width: proxy.size.width, color: AppColors.accent)
                    segment(shares.other, width: proxy.size.width, color: AppColors.Text.tertiary)
                    segment(shares.rest, width: proxy.size.width, color: isOver ? AppColors.Money.negative : AppColors.Money.income)
                }
            }
            .frame(height: Constants.barHeight)
            .background(AppColors.Fill.placeholder, in: Capsule())
            .accessibilityHidden(true)
            HStack(spacing: Spacing.md) {
                legend(Strings.BudgetEditor.legendCategories, color: AppColors.accent)
                legend(Strings.Budgets.everythingElse, color: AppColors.Text.tertiary)
                legend(isOver ? Strings.BudgetEditor.legendOverIncome : Strings.BudgetEditor.savings, color: isOver ? AppColors.Money.negative : AppColors.Money.income)
            }
        }
        .padding(Spacing.md)
        .cardBackground(.raised)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.summary)
    }

    private var linesCard: some View {
        VStack(spacing: 0) {
            ForEach(viewModel.categoryLines) { line in
                lineRow(line, subtitle: nil) {
                    withAnimation { viewModel.removeLine(id: line.id) }
                }
                    .contextMenu {
                        Button(role: .destructive) {
                            viewModel.removeLine(id: line.id)
                        } label: {
                            Label(Strings.BudgetEditor.removeLine, icon: Icons.Budgets.removeLine)
                        }
                    }
            }
            lineRow(viewModel.other, subtitle: Strings.Budgets.everythingElseSubtitle)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.everythingElseRow)
            addCategoryRow
        }
        .cardBackground(.raised)
    }

    private var addCategoryRow: some View {
        Button {
            actionHandler.handle(BudgetsActions.addCategories(excludedCategoryIds: viewModel.categoryIdsInPlan))
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(icon: Icons.Budgets.addCategory)
                    .font(AppFonts.subheadlineEmphasized)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.iconContainer, height: Size.iconContainer)
                    .background(AppColors.accentSoft, in: Circle())
                Text(Strings.BudgetEditor.addCategory)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.accent)
                Spacer()
            }
            .padding(.leading, deleteColumnWidth)
            .padding(.trailing, Spacing.md)
            .frame(minHeight: Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.addCategoryButton)
    }

    private var deleteButton: some View {
        Button {
            viewModel.isDeleteConfirmationPresented = true
        } label: {
            Text(Strings.BudgetEditor.deletePlan)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Money.negative)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .background(AppColors.Background.surfaceRaised, in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.deletePlanButton)
    }

    private var footer: String {
        viewModel.isOverPlanned
            ? Strings.BudgetEditor.editorFooterOver(money(viewModel.savings.magnitude))
            : (viewModel.income.amount.isZero ? Strings.BudgetEditor.editorIncomeRequired : Strings.BudgetEditor.editorFooter)
    }

    // MARK: - Private Variables

    @ScaledMetric(relativeTo: .body)
    private var deleteGlyphWidth = Constants.deleteGlyphWidth
    @StateObject private var viewModel: BudgetPlanEditorViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.analyticsService)
    private var analytics: any AnalyticsService
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize

    private var deleteColumnWidth: CGFloat { deleteGlyphWidth + Spacing.md + Spacing.sm }

    /// A line's name and amount: side by side, or stacked at accessibility text sizes.
    private var lineTextLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: Spacing.sm))
    }

    // MARK: - Constants

    private enum Constants {
        static let barHeight: CGFloat = 10
        static let segmentGap: CGFloat = 2
        static let legendDot: CGFloat = 8
        static let deleteGlyphWidth: CGFloat = 20
        static let deleteAlertId = "delete_budget_plan"
    }
}

// MARK: - Private Methods

private extension BudgetPlanEditorScreen {
    func money(_ amount: Amount) -> String {
        BudgetMoneyFormatter.format(amount, currencyCode: viewModel.currencyCode)
    }

    func lineRow(
        _ line: BudgetPlanEditorViewModel.Line,
        subtitle: String?,
        onDelete: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: 0) {
            if let onDelete {
                Button(action: onDelete) {
                    Image(icon: Icons.Budgets.deleteLine)
                        .font(AppFonts.body)
                        .symbolRenderingMode(.multicolor)
                        .frame(width: deleteGlyphWidth, height: deleteGlyphWidth)
                        .padding(.leading, Spacing.md)
                        .padding(.trailing, Spacing.sm)
                        .frame(minHeight: Size.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.BudgetEditor.removeLineAccessibility(line.title))
                .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.deleteLine(line.id))
            } else {
                Color.clear
                    .frame(width: deleteColumnWidth, height: Size.touchTarget)
                    .accessibilityHidden(true)
            }
            Button {
                viewModel.beginEditing(lineId: line.id)
            } label: {
                HStack(spacing: Spacing.sm) {
                    lineIcon(line)
                    // At accessibility sizes the amount goes under the name, so neither is squeezed.
                    lineTextLayout {
                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text(line.title)
                                .font(AppFonts.body)
                                .foregroundStyle(AppColors.Text.primary)
                            if let subtitle {
                                Text(subtitle)
                                    .font(AppFonts.footnote)
                                    .foregroundStyle(AppColors.Text.secondary)
                            }
                        }
                        if !dynamicTypeSize.isAccessibilitySize {
                            Spacer(minLength: Spacing.xs)
                        }
                        Text(money(line.amount))
                            .font(AppFonts.amountRow)
                            .foregroundStyle(AppColors.Text.primary)
                            .fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.trailing, Spacing.md)
                .frame(minHeight: Size.row)
                .overlay(alignment: .bottom) {
                    AppColors.separator
                        .frame(height: 1)
                        .padding(.leading, Size.iconContainer + Spacing.sm)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(UITestIdentifiers.BudgetEditor.line(line.id))
        }
    }

    @ViewBuilder
    func lineIcon(_ line: BudgetPlanEditorViewModel.Line) -> some View {
        if let iconId = line.iconId {
            CategoryIconView(iconId: iconId, on: .raised)
        } else {
            Image(icon: Icons.Budgets.everythingElse)
                .font(AppFonts.subheadlineEmphasized)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(width: Size.iconContainer, height: Size.iconContainer)
                .background(AppColors.Background.sheet, in: Circle())
                .accessibilityHidden(true)
        }
    }

    func segment(
        _ share: Double,
        width: CGFloat,
        color: Color
    ) -> some View {
        Capsule()
            .fill(color)
            .frame(width: max(width * CGFloat(share) - Constants.segmentGap, 0))
            .opacity(share > 0 ? 1 : 0)
    }

    func legend(
        _ title: String,
        color: Color
    ) -> some View {
        HStack(spacing: Spacing.xxs) {
            Circle()
                .fill(color)
                .frame(width: Constants.legendDot, height: Constants.legendDot)
            Text(title)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
        }
    }
}

/// Amount texts for `AmountValueView`: the currency's digits with grouping ("4,200.00").
enum BudgetAmountText {
    static func input(
        _ amount: Amount,
        currencyCode: String
    ) -> String {
        let digits = Amount.fractionDigits(currencyCode: currencyCode)
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        return formatter.string(from: amount.decimal as NSDecimalNumber) ?? amount.plainString(fractionDigits: digits)
    }
}
