import SwiftUI

/// Loading indicator view.
public struct LoadingView: View {
    // MARK: - Public Variables

    let message: String?

    // MARK: - Constructors

    public init(message: String? = nil) {
        self.message = message
    }

    // MARK: - Public Methods

    public var body: some View {
        VStack(spacing: Spacing.md) {
            ProgressView()
                .scaleEffect(1.5)

            if let message = message {
                Text(message)
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.Text.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.Background.grouped.opacity(0.8))
    }
}

#if !os(Android)
#Preview {
    LoadingView(message: "Loading accounts...")
}
#endif
