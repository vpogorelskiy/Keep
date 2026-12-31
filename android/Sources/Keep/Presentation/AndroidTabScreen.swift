import Assets
import CoreUI
import SwiftUI

/// Root navigation stack of a tab: Settings on the left, a centred title, the screen's buttons on the right
/// (`design/android.md`).
///
/// It is Android's counterpart of CoreUI's `TabNavigationScreen`.
struct AndroidTabScreen<Content: View>: View {
    // MARK: - Constructors

    /// - Parameter path: what is pushed on the tab's stack; tabs that push nothing leave it out.
    init(
        path: Binding<NavigationPath>? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.path = path
        self.content = content
    }

    // MARK: - UI Structure

    var body: some View {
        NavigationStack(path: path ?? $ownPath) {
            content()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            settingsHandler.openSettings()
                        } label: {
                            Image(icon: Icons.AppUI.settings, weight: .bold)
                                .foregroundStyle(AppColors.Text.primary)
                        }
                        .accessibilityLabel(Text(Strings.Common.settings))
                        .accessibilityIdentifier(UITestIdentifiers.Navigation.settingsButton)
                    }
                }
        }
    }

    // MARK: - Private Variables

    private let path: Binding<NavigationPath>?
    private let content: () -> Content

    @State private var ownPath = NavigationPath()

    @Environment(\.settingsNavigationHandler) private var settingsHandler
}
