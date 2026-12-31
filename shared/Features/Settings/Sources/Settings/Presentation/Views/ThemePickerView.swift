import Assets
import CoreUI
import CoreUtilities
import SwiftUI

/// A screen that lets the user pick between System, Light, and Dark themes.
struct ThemePickerView: View {
    private let currentTheme: AppColorScheme
    private let onSelect: (AppColorScheme) -> Void

    init(
        currentTheme: AppColorScheme,
        onSelect: @escaping (AppColorScheme) -> Void
    ) {
        self.currentTheme = currentTheme
        self.onSelect = onSelect
    }

    var body: some View {
        List {
            themeRow(.system)
                .systemListRowBackground()
            themeRow(.light)
                .systemListRowBackground()
            themeRow(.dark)
                .systemListRowBackground()
        }
        .systemListBackground()
        .navigationTitle(Strings.Settings.theme)
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(currentTheme.colorScheme)
    }

    @ViewBuilder
    private func themeRow(_ theme: AppColorScheme) -> some View {
        Button {
            onSelect(theme)
        } label: {
            HStack(spacing: Spacing.md) {
                Text(themeLabel(for: theme))
                    .font(AppFonts.body)
                    .foregroundColor(AppColors.Text.primary)

                Spacer()

                if theme == currentTheme {
                    Image(icon: Icons.Common.success, weight: .bold)
                        .scaledFont(size: 16, weight: .bold)
                        .foregroundColor(AppColors.Text.secondary)
                }
            }
            .contentShape(Rectangle())
        }
    }
}

private func themeLabel(for scheme: AppColorScheme) -> String {
    switch scheme {
    case .system: return Strings.Settings.themeSystem
    case .light:  return Strings.Settings.themeLight
    case .dark:   return Strings.Settings.themeDark
    }
}
