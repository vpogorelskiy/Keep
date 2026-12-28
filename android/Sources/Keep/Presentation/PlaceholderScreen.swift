import Assets
import CoreUI
import SwiftUI

/// What a screen that isn't on Android yet shows: its icon over its title.
struct PlaceholderScreen: View {
    // MARK: - Public Variables

    let title: String
    let icon: String

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.md) {
            Image(icon: icon)
                .font(.largeTitle)
            Text(title)
                .font(AppFonts.title3)
        }
        .foregroundStyle(AppColors.Text.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.Background.grouped)
        .navigationTitle(title)
    }
}
