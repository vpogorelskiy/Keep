import AccountsApi
import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import SwiftUI

public enum AccountFormMode {
    case create
    case edit(Account)
}

/// The add and edit account form.
///
/// It has a name card with the icon, a card with type, currency and starting balance, a card with the net
/// worth and default toggles, and Delete Account when editing. Type, currency and icon open pickers through
/// `AddAccountActions`.
public struct AddAccountScreen: View {
    // MARK: - Constructors

    public init(viewModel: AddAccountViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
        Group {
            if viewModel.state == .loadingAccount {
                LoadingView(message: Strings.Accounts.loading)
            } else {
                form
            }
        }
        .sheetBackground()
        .navigationTitle(isEditMode ? Strings.Common.editAccount : Strings.Common.addAccount)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarWithoutSystemGlass {
            ToolbarItem(placement: .confirmationAction) { saveButton }
        }
        .alert(
            Strings.Common.error,
            isPresented: .constant(errorMessage != nil),
            presenting: errorMessage
        ) { _ in
            Button(Strings.Common.close, role: .cancel) {
                analytics.track(.alertActionTapped(alertId: "account_save_error", action: .cancel))
                viewModel.dismissError()
            }
        } message: { message in
            Text(message)
        }
        .alert(
            Strings.Accounts.deleteAccountAlertTitle(accountName: viewModel.deletionAccountName),
            isPresented: $isConfirmingDelete
        ) {
            Button(Strings.Common.cancel, role: .cancel) {}
            Button(Strings.Common.delete, role: .destructive) {
                analytics.track(.alertActionTapped(alertId: "delete_account", action: .delete))
                viewModel.deleteAccount()
            }
        } message: {
            Text(Strings.Accounts.deleteAccountAlertMessage)
        }
        .task {
            viewModel.start()
        }
        .onChange(of: viewModel.state) { _, newState in
            if newState == .saved || newState == .deleted {
                dismiss()
            }
        }
        .trackScreen(.addAccount)
    }

    private var form: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                nameCard

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    detailsCard
                    footnote(Strings.Accounts.formTypeFootnote)
                }

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    togglesCard
                    footnote(Strings.Accounts.formNetWorthFootnote)
                }

                if isEditMode {
                    deleteButton
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var nameCard: some View {
        HStack(spacing: Spacing.sm) {
            Button {
                actionHandler.handle(AddAccountActions.selectIcon)
            } label: {
                iconPreview
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Strings.Accounts.formChangeIcon)
            .accessibilityIdentifier(UITestIdentifiers.Accounts.iconRow)

            TextField(Strings.Accounts.formName, text: $viewModel.name)
                .plainTextField()
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .textContentType(.name)
                .accessibilityIdentifier(UITestIdentifiers.Accounts.nameField)

            if !viewModel.name.isEmpty {
                Button {
                    viewModel.name = ""
                } label: {
                    Image(icon: Icons.DesignSystem.clear)
                        .foregroundStyle(AppColors.Text.tertiary)
                        .frame(width: Size.touchTarget, height: Size.touchTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Strings.Accounts.formClearName)
            }
        }
        .padding(.leading, Spacing.sm)
        .padding(.vertical, Spacing.sm)
        .cardBackground(.raised)
    }

    /// The account's icon with a pencil badge; tapping it opens the icon picker.
    private var iconPreview: some View {
        CategoryIconView(iconId: viewModel.selectedIcon, size: .large, on: .raised)
            .overlay(alignment: .bottomTrailing) {
                Image(icon: Icons.Accounts.editIcon)
                    .font(AppFonts.caption2)
                    .foregroundStyle(AppColors.onAccent)
                    .frame(width: badgeSize, height: badgeSize)
                    .background(AppColors.accent, in: Circle())
                    .offset(x: badgeOffset, y: badgeOffset)
                    .accessibilityHidden(true)
            }
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            Button {
                actionHandler.handle(AddAccountActions.selectType)
            } label: {
                FormRow(
                    Strings.Accounts.formTypeLabel,
                    value: viewModel.selectedType.displayName,
                    showsSeparator: true
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Accounts.typeRow)

            Button {
                actionHandler.handle(AddAccountActions.selectCurrency)
            } label: {
                FormRow(Strings.Accounts.formCurrency, value: viewModel.currencyCode, showsSeparator: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(UITestIdentifiers.Accounts.currencyRow)

            // The whole row focuses the field; VoiceOver reads the field with the label as its name.
            HStack(spacing: Spacing.sm) {
                Text(Strings.Accounts.formStartingBalance)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    .accessibilityHidden(true)
                Spacer(minLength: Spacing.xs)
                TextField("", text: $viewModel.initialBalance)
                    .plainTextField()
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                    // Has a minus key: credit cards and loans start below zero.
                    .keyboardType(.numbersAndPunctuation)
                    .multilineTextAlignment(.trailing)
                    .focused($isBalanceFocused)
                    .accessibilityLabel(Strings.Accounts.formStartingBalance)
                    .accessibilityIdentifier(UITestIdentifiers.Accounts.initialBalanceField)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Size.touchTarget)
            .contentShape(Rectangle())
            .onTapGesture { isBalanceFocused = true }
        }
        .cardBackground(.raised)
    }

    private var togglesCard: some View {
        VStack(spacing: 0) {
            toggleRow(Strings.Accounts.formIncludeInNetWorth, isOn: $viewModel.isIncludedInTotal, showsSeparator: true)
                .accessibilityIdentifier(UITestIdentifiers.Accounts.includeInTotalToggle)

            toggleRow(Strings.Accounts.formDefaultAccount, isOn: $viewModel.isDefault, showsSeparator: false)
                .disabled(viewModel.isDefaultLocked)
                .accessibilityIdentifier(UITestIdentifiers.Accounts.defaultAccountToggle)
        }
        .cardBackground(.raised)
    }

    private var deleteButton: some View {
        Button {
            isConfirmingDelete = true
        } label: {
            Text(Strings.Accounts.deleteAccount)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Money.negative)
                .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isBusy)
        .cardBackground(.raised)
        .accessibilityIdentifier(UITestIdentifiers.Accounts.deleteAccountButton)
    }

    private var saveButton: some View {
        ConfirmButton(
            accessibilityLabel: Strings.Common.save,
            isEnabled: viewModel.isFormValid && !viewModel.isBusy
        ) {
            viewModel.save()
        }
        .accessibilityIdentifier(UITestIdentifiers.Accounts.saveButton)
    }

    // MARK: - Private Variables

    @State private var viewModel: AddAccountViewModel
    @State private var isConfirmingDelete = false
    @FocusState private var isBalanceFocused: Bool
    /// The pencil badge grows with Dynamic Type, like the glyph inside it.
    @ScaledMetric(relativeTo: .caption2)
    private var badgeSize: CGFloat = Constants.badgeSize
    @ScaledMetric(relativeTo: .caption2)
    private var badgeOffset: CGFloat = Constants.badgeOffset
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.analyticsService)
    private var analytics

    // MARK: - Constants

    private enum Constants {
        static let badgeSize: CGFloat = 20
        static let badgeOffset: CGFloat = 3
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension AddAccountScreen {
    var isEditMode: Bool {
        if case .edit = viewModel.formMode {
            return true
        }
        return false
    }

    var errorMessage: String? {
        if case .error(let message) = viewModel.state {
            return message
        }
        return nil
    }

    func footnote(_ text: String) -> some View {
        Text(text)
            .font(AppFonts.footnote)
            .foregroundStyle(AppColors.Text.secondary)
            .padding(.horizontal, Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    func toggleRow(_ title: String, isOn: Binding<Bool>, showsSeparator: Bool) -> some View {
        Toggle(isOn: isOn) {
            Text(title)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
        }
        .tint(AppColors.accent)
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Size.touchTarget)
        .overlay(alignment: .bottom) {
            if showsSeparator {
                AppColors.separator
                    .frame(height: Constants.separatorHeight)
                    .padding(.leading, Spacing.md)
            }
        }
    }
}
