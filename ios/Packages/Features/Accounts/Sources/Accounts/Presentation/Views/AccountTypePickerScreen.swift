import AccountsApi
import Analytics
import Assets
import CoreDomain
import CoreUI
import SwiftUI

/// Account type picker, pushed from the account form: the types in the Accounts list's groups, each
/// with its icon and what it covers. Picking one sends `AccountTypePickerActions.select`.
struct AccountTypePickerScreen: View {
    // MARK: - Constructors

    init(selectedType: AccountType) {
        self.selectedType = selectedType
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ForEach(AccountGroupKind.allCases, id: \.self) { group in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        SectionHeader(group.title)
                        VStack(spacing: 0) {
                            ForEach(Array(group.types.enumerated()), id: \.element) { index, type in
                                typeRow(type, showsSeparator: index < group.types.count - 1)
                            }
                        }
                        .cardBackground(.raised)
                    }
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
        }
        .background(AppColors.Background.sheet)
        .navigationTitle(Strings.Accounts.formType)
        .navigationBarTitleDisplayMode(.inline)
        .trackScreen(.accountType)
    }

    // MARK: - Private Variables

    private let selectedType: AccountType
    @Environment(\.actionHandler)
    private var actionHandler

    // MARK: - Constants

    private enum Constants {
        static let separatorHeight: CGFloat = 1
    }
}

// MARK: - Private Methods

private extension AccountTypePickerScreen {
    func typeRow(_ type: AccountType, showsSeparator: Bool) -> some View {
        let isSelected = type == selectedType
        return Button {
            actionHandler.handle(AccountTypePickerActions.select(type))
        } label: {
            // The checkmark sits beside the row, not over it, so long descriptions end before it.
            HStack(spacing: 0) {
                MoneyRow(
                    iconId: type.iconId,
                    title: type.displayName,
                    subtitle: type.typeDescription,
                    on: .raised
                )
                if isSelected {
                    Image(systemName: Icons.DesignSystem.confirm)
                        .font(AppFonts.bodyBold)
                        .foregroundStyle(AppColors.accent)
                        .padding(.trailing, Spacing.md)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottom) {
                if showsSeparator {
                    AppColors.separator
                        .frame(height: Constants.separatorHeight)
                        .padding(.leading, Spacing.md + Size.iconContainer + Spacing.sm)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(UITestIdentifiers.Accounts.typeOption(type.rawValue))
    }
}
