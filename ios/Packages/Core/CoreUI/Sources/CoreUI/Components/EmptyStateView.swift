import Assets
import SwiftUI

/// A placeholder shown when a list has no data.
public struct EmptyStateView: View {
    // MARK: - Public Variables

    let title: String
    let message: String
    let icon: String?
    let actionTitle: String?
    let actionAccessibilityIdentifier: String?
    let action: (() -> Void)?

    // MARK: - Constructors

    public init(
        title: String,
        message: String,
        icon: String? = nil,
        actionTitle: String? = nil,
        actionAccessibilityIdentifier: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.message = message
        self.icon = icon
        self.actionTitle = actionTitle
        self.actionAccessibilityIdentifier = actionAccessibilityIdentifier
        self.action = action
    }

    // MARK: - Public Methods

    public var body: some View {
        VStack(spacing: Spacing.lg) {
            if let icon = icon {
                Image(systemName: icon)
                    .scaledFont(size: 60, relativeTo: .largeTitle)
                    .foregroundColor(AppColors.Text.secondary)
            }

            VStack(spacing: Spacing.sm) {
                Text(title)
                    .font(AppFonts.title3)
                    .foregroundColor(AppColors.Text.primary)

                Text(message)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.Text.secondary)
                    .multilineTextAlignment(.center)
            }

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(AppFonts.headline)
                        .foregroundColor(AppColors.accent)
                }
                .optionalAccessibilityIdentifier(actionAccessibilityIdentifier)
                .padding(.top, Spacing.sm)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#if !os(Android)
#Preview {
    EmptyStateView(
        title: "No Accounts",
        message: "You haven't created any accounts yet.\nTap the button below to add your first account.",
        icon: Icons.Accounts.default,
        actionTitle: "Add Account"
    )        {}
}
#endif
