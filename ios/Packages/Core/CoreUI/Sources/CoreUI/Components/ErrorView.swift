import Assets
import SwiftUI

/// A message with a Retry button.
public struct ErrorView: View {
    public init(message: String, retry: @escaping () -> Void) {
        self.message = message
        self.retry = retry
    }

    public var body: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: Icons.Common.error)
                .scaledFont(size: 50, relativeTo: .largeTitle)
                .foregroundColor(AppColors.Money.negative)

            Text(Strings.Common.error)
                .font(AppFonts.title3)

            Text(message)
                .font(AppFonts.body)
                .foregroundColor(AppColors.Text.secondary)
                .multilineTextAlignment(.center)

            Button(action: retry) {
                Text(Strings.Common.tryAgain)
                    .font(AppFonts.headline)
                    .foregroundColor(AppColors.onAccent)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.sm)
                    .background(AppColors.accent)
                    .cornerRadius(CornerRadius.control)
            }
        }
        .padding()
    }

    private let message: String
    private let retry: () -> Void
}
