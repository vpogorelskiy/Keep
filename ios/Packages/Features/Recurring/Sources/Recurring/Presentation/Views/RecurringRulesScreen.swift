import Analytics
import Assets
import CoreUI
import RecurringApi
import SwiftUI

/// Settings › Manage › Recurring (Penpot "Recurring Transactions").
///
/// Active rules by next date, then Ended (muted), a "Swipe left to delete." footnote, and an empty state. `+`
/// opens New Recurring; a row opens Edit Recurring, except a rule from a newer app. A failed delete, or an
/// Edit Recurring that couldn't open its rule, shows a toast here.
public struct RecurringRulesScreen: View {
    // MARK: - Constructors

    /// `viewModel` is built once: the router rebuilds this view whenever Settings re-renders.
    public init(viewModel: @autoclosure @escaping () -> RecurringRulesViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel())
    }

    // MARK: - UI Structure

    public var body: some View {
        content
            .background(AppColors.Background.sheet)
            .navigationTitle(Strings.Recurring.listTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarWithoutSystemGlass {
                ToolbarItem(placement: .navigationBarTrailing) {
                    GlassIconButton(
                        systemName: Icons.DesignSystem.add,
                        accessibilityLabel: Strings.Recurring.formNewTitle
                    ) {
                        actionHandler.handle(RecurringRulesActions.addRule)
                    }
                    .accessibilityIdentifier(UITestIdentifiers.Recurring.addButton)
                }
            }
            .alert(
                Strings.Recurring.deleteTitle(name: viewModel.pendingDeletion?.title ?? ""),
                isPresented: Binding(
                    get: { viewModel.pendingDeletion != nil },
                    set: { if !$0 { viewModel.pendingDeletion = nil } }
                ),
                presenting: viewModel.pendingDeletion
            ) { row in
                Button(Strings.Common.cancel, role: .cancel) {}
                Button(Strings.Common.delete, role: .destructive) {
                    analytics.track(.alertActionTapped(alertId: Constants.deleteAlertId, action: .delete))
                    Task { await viewModel.confirmDelete(row) }
                }
            } message: { _ in
                Text(Strings.Recurring.deleteMessage)
            }
            .toast($viewModel.toast)
            .task {
                viewModel.start()
            }
            .trackScreen(.recurringRules)
    }

    @ViewBuilder private var content: some View {
        if !viewModel.hasLoaded {
            LoadingView(message: Strings.Common.loading)
        } else if viewModel.isEmpty {
            EmptyStateView(
                title: Strings.Recurring.emptyTitle,
                message: Strings.Recurring.emptyMessage,
                icon: Icons.Recurring.repeat
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Recurring.emptyState)
        } else {
            list
        }
    }

    private var list: some View {
        List {
            if !viewModel.activeRows.isEmpty {
                Section {
                    ForEach(viewModel.activeRows) { row($0) }
                } footer: {
                    if viewModel.endedRows.isEmpty {
                        footnote
                    }
                }
            }
            if !viewModel.endedRows.isEmpty {
                Section {
                    ForEach(viewModel.endedRows) { row($0) }
                } header: {
                    SectionHeader(Strings.Recurring.listEndedSection)
                        .font(AppFonts.footnoteEmphasized)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier(UITestIdentifiers.Recurring.endedSection)
                } footer: {
                    footnote
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Spacing.betweenSections)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.list)
    }

    private var footnote: some View {
        Text(Strings.Recurring.listFootnote)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .accessibilityIdentifier(UITestIdentifiers.Recurring.footnote)
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: RecurringRulesViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.analyticsService)
    private var analytics

    // MARK: - Constants

    private enum Constants {
        static let deleteAlertId = "delete_recurring_rule"
    }
}

// MARK: - Private Methods

private extension RecurringRulesScreen {
    func row(_ row: RecurringRulesViewModel.Row) -> some View {
        Group {
            if row.isEditable {
                Button {
                    actionHandler.handle(RecurringRulesActions.editRule(id: row.id))
                } label: {
                    moneyRow(row)
                }
                .buttonStyle(.plain)
            } else {
                // A rule from a newer app can't be opened; it can still be deleted.
                moneyRow(row)
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.row(name: row.title))
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                viewModel.requestDelete(row)
            } label: {
                Text(Strings.Common.delete)
            }
            .accessibilityIdentifier(UITestIdentifiers.Recurring.swipeDelete)
        }
    }

    func moneyRow(_ row: RecurringRulesViewModel.Row) -> some View {
        MoneyRow(
            iconId: row.iconId,
            title: row.title,
            subtitle: row.subtitle,
            // "Monthly · Next 28 Nov · Automatic" wraps instead of losing its end next to a wide amount.
            subtitleLineLimit: nil,
            trailing: trailing(of: row),
            kind: row.kind,
            on: .raised,
            // Ended rules are muted with secondary text colors, not an opacity that drops contrast.
            isMuted: row.isEnded
        )
    }

    /// The amount, "Any amount", or nothing when the amount is hidden (its account is gone).
    func trailing(of row: RecurringRulesViewModel.Row) -> MoneyRow.Trailing? {
        if row.isAmountHidden { return nil }
        return row.amountText.map(MoneyRow.Trailing.amount) ?? .placeholder(Strings.Common.anyAmount)
    }
}
