import Analytics
import Assets
import CoreDomain
import CoreUI
import RecurringApi
import SwiftUI
import TagsApi

/// New / Edit Recurring (Penpot "Recurring Transactions"), pushed inside the Settings sheet with ✕ / ✓.
///
/// Expense | Income; a card with Name, Amount (the amount sheet; disabled without an account, with a footnote
/// under the card), Account › (a draft rule with an account shows ⓧ instead of the chevron, clearing it to
/// Any account) and Category › (with their catalogue icons), Tags ›; Starts above the shared schedule, Create
/// as and reminder cards; Delete Recurring when editing. ✓ on a shared rule switched to Draft asks first
/// ("Make … a draft?"). Account and Category go through `RecurringRuleFormActions`, resolved by the router.
struct RecurringRuleFormView: View {
    // MARK: - Constructors

    init(
        viewModel: RecurringRuleFormViewModel,
        tagsViewsFactory: any TagsViewsFactory
    ) {
        self.viewModel = viewModel
        self.tagsViewsFactory = tagsViewsFactory
    }

    // MARK: - UI Structure

    var body: some View {
        Group {
            if viewModel.isLoading {
                LoadingView(message: Strings.Common.loading)
            } else {
                form
            }
        }
        .sheetBackground()
        .navigationTitle(viewModel.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarWithoutSystemGlass {
            ToolbarItem(placement: .cancellationAction) {
                GlassIconButton(icon: Icons.DesignSystem.close, accessibilityLabel: Strings.Common.close) {
                    analytics.track(.closeTapped(screen: viewModel.analyticsScreen))
                    dismiss()
                }
                .accessibilityIdentifier(UITestIdentifiers.Recurring.formCloseButton)
            }
            ToolbarItem(placement: .confirmationAction) {
                ConfirmButton(accessibilityLabel: Strings.Common.save, isEnabled: viewModel.isValid) {
                    Task { await viewModel.save() }
                }
                .accessibilityIdentifier(UITestIdentifiers.Recurring.formConfirmButton)
            }
        }
        .alert(
            Strings.Recurring.makeDraftTitle(name: viewModel.makeDraftConfirmation ?? ""),
            isPresented: Binding(
                get: { viewModel.makeDraftConfirmation != nil },
                set: { if !$0 { viewModel.makeDraftConfirmation = nil } }
            )
        ) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Recurring.makeDraftConfirm) {
                analytics.track(.alertActionTapped(alertId: Constants.makeDraftAlertId, action: .confirm))
                Task { await viewModel.confirmMakeDraft() }
            }
        } message: {
            Text(Strings.Recurring.makeDraftMessage)
        }
        .alert(Strings.Recurring.deleteTitle(name: viewModel.displayName), isPresented: $viewModel.isConfirmingDelete) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.delete, role: .destructive) {
                analytics.track(.alertActionTapped(alertId: Constants.deleteAlertId, action: .delete))
                Task { await viewModel.confirmDelete() }
            }
        } message: {
            Text(Strings.Recurring.deleteMessage)
        }
        .sheet(
            item: Binding(
                get: { viewModel.amountSheetState },
                set: { if $0 == nil { viewModel.closeAmountSheet() } }
            )
        ) { state in
            AmountKeypadSheet(
                title: Strings.Recurring.formAmount,
                amountValue: state.amountValue,
                currency: state.currency,
                confirmTitle: Strings.Common.done,
                isConfirmEnabled: state.isConfirmEnabled,
                onKey: viewModel.pressAmountKey,
                onConfirm: viewModel.confirmAmount,
                onClose: viewModel.closeAmountSheet
            )
            .sheetEdgeBackground()
        }
        .sheet(isPresented: $isTagsPickerPresented) {
            tagsViewsFactory.buildTagsPickerSheet(
                selectedTags: Binding(get: { viewModel.tags }, set: { viewModel.setTags($0) })
            )
            .sheetEdgeBackground()
        }
        .toast($toast)
        .onChange(of: viewModel.failureMessage) { _, message in
            guard let message else { return }
            toast = Toast(message: message, icon: Icons.Recurring.failure)
            viewModel.failureMessage = nil
        }
        .onChange(of: viewModel.didFinish) { _, didFinish in
            if didFinish {
                dismiss()
            }
        }
        .task {
            await viewModel.observeLookups()
        }
        .task {
            await viewModel.load()
        }
        .trackScreen(viewModel.analyticsScreen)
    }

    private var form: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                typePicker
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    detailsCard
                    if let footnote = viewModel.accountFootnote {
                        Text(footnote)
                            .font(AppFonts.footnote)
                            .foregroundStyle(AppColors.Text.secondary)
                            .padding(.horizontal, Spacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier(UITestIdentifiers.Recurring.accountFootnote)
                    }
                }
                RepeatSettingsSection(viewModel: viewModel.repeatSettings) {
                    startsRow
                }
                if viewModel.isEditing {
                    deleteButton
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var typePicker: some View {
        CapsuleSegmentedControl(
            selection: Binding(get: { viewModel.type }, set: { viewModel.setType($0) }),
            segments: [TransactionType.expense, .income].map { .init($0, title: Strings.Common.typeName($0.rawValue)) }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.typeSegment)
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            nameRow
            amountRow
            accountRow
            rowButton(
                Strings.Common.category,
                value: viewModel.categoryName,
                valueIconId: viewModel.categoryIconId,
                identifier: UITestIdentifiers.Recurring.categoryRow
            ) {
                actionHandler.handle(RecurringRuleFormActions.selectCategory(categoryType: viewModel.categoryType))
            }
            rowButton(
                Strings.Common.formTags,
                value: viewModel.tagsText,
                showsSeparator: false,
                identifier: UITestIdentifiers.Recurring.tagsRow
            ) {
                isTagsPickerPresented = true
            }
        }
        .cardBackground(.raised)
    }

    /// Like Penpot, no chevron: it opens the amount sheet. Disabled and dimmed without an account.
    private var amountRow: some View {
        let isEnabled = viewModel.isAmountEnabled
        return Button {
            viewModel.openAmountSheet()
        } label: {
            FormRow(
                Strings.Recurring.formAmount,
                value: viewModel.amountText,
                titleColor: isEnabled ? AppColors.Text.primary : AppColors.Text.tertiary,
                valueColor: isEnabled ? AppColors.Text.secondary : AppColors.Text.tertiary,
                accessory: .none,
                showsSeparator: true
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.amountRow)
    }

    /// Opens the account picker. A draft rule with an account has ⓧ in place of the chevron, which
    /// clears it to Any account (and the amount with it).
    private var accountRow: some View {
        HStack(spacing: 0) {
            Button {
                actionHandler.handle(RecurringRuleFormActions.selectAccount)
            } label: {
                FormRow(
                    Strings.Common.account,
                    value: viewModel.accountName,
                    valueIconId: viewModel.accountIconId,
                    accessory: viewModel.showsClearAccountButton ? .none : .chevron
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Recurring.accountRow)
            if viewModel.showsClearAccountButton {
                Button {
                    viewModel.clearAccount()
                } label: {
                    Image(icon: Icons.DesignSystem.clear)
                        .font(AppFonts.body)
                        .foregroundStyle(AppColors.Text.tertiary)
                        .frame(width: Size.touchTarget, height: Size.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // Into the row's trailing padding, so ⓧ sits where the chevron would.
                .padding(.leading, -Spacing.md)
                .accessibilityLabel(Strings.Recurring.formClearAccount)
                .accessibilityIdentifier(UITestIdentifiers.Recurring.accountClearButton)
            }
        }
        .overlay(alignment: .bottom) { separator }
    }

    /// The whole row focuses the field; VoiceOver reads the field with "Name" as its name.
    private var nameRow: some View {
        HStack(spacing: Spacing.sm) {
            Text(Strings.Recurring.formName)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .accessibilityHidden(true)
            Spacer(minLength: Spacing.xs)
            TextField(viewModel.namePlaceholder, text: $viewModel.name)
                .plainTextField()
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .multilineTextAlignment(.trailing)
                .textInputAutocapitalization(.sentences)
                .focused($isNameFocused)
                .accessibilityLabel(Strings.Recurring.formName)
                .accessibilityIdentifier(UITestIdentifiers.Recurring.nameField)
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) { separator }
        .contentShape(Rectangle())
        .onTapGesture { isNameFocused = true }
    }

    private var startsRow: some View {
        DatePicker(
            Strings.Recurring.formStarts,
            selection: Binding(
                get: { viewModel.repeatSettings.startDate },
                set: { viewModel.repeatSettings.setStartDate($0) }
            ),
            displayedComponents: [.date]
        )
        .font(AppFonts.body)
        .foregroundStyle(AppColors.Text.primary)
        .tint(AppColors.accent)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.startsPicker)
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) { separator }
    }

    private var deleteButton: some View {
        Button {
            viewModel.requestDelete()
        } label: {
            Text(Strings.Recurring.formDelete)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Money.negative)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSaving)
        .cardBackground(.raised)
        .accessibilityIdentifier(UITestIdentifiers.Recurring.deleteButton)
    }

    private var separator: some View {
        AppColors.separator
            .frame(height: Constants.separatorHeight)
            .padding(.leading, Spacing.md)
    }

    // MARK: - Private Variables

    @Bindable private var viewModel: RecurringRuleFormViewModel
    @State private var isTagsPickerPresented = false
    @State private var toast: Toast?
    @FocusState private var isNameFocused: Bool
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics
    private let tagsViewsFactory: any TagsViewsFactory

    // MARK: - Constants

    private enum Constants {
        static let deleteAlertId = "delete_recurring_rule"
        static let makeDraftAlertId = "make_recurring_rule_draft"
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension RecurringRuleFormView {
    func rowButton(
        _ title: String,
        value: String?,
        valueIconId: String? = nil,
        showsSeparator: Bool = true,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            FormRow(title, value: value, valueIconId: valueIconId, showsSeparator: showsSeparator)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
