import Assets
import CoreUI
import SwiftUI

/// Root navigation stack of a tab: a left-aligned title with Settings on the right (`design/android.md`).
///
/// It is Android's counterpart of CoreUI's `TabNavigationScreen`, whose gear sits on the left.
struct AndroidTabScreen<Content: View>: View {
    // MARK: - Constructors

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack {
            content()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            settingsHandler.openSettings()
                        } label: {
                            Image(icon: Icons.AppUI.settings, weight: .bold)
                                .foregroundStyle(AppColors.Text.primary)
                        }
                        .accessibilityLabel(Text(Strings.Common.settings))
                    }
                }
        }
    }

    // MARK: - Private Variables

    private let content: () -> Content

    @Environment(\.settingsNavigationHandler) private var settingsHandler
}
