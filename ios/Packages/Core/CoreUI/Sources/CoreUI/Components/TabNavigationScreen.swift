import Assets
import SwiftUI

/// Root navigation stack of a tab: inline title and a gear button in the top-left (on the
/// toolbar's own glass) that opens Settings through `\.settingsNavigationHandler`.
public struct TabNavigationScreen<Content: View>: View {

    public typealias ContentBuilder = (Binding<NavigationPath>) -> Content

    // MARK: - Constructors

    /// - Parameter content: The tab's root view builder.
    public init(@ViewBuilder content: @escaping ContentBuilder) {
        self.content = content
    }

    // MARK: - Public Methods

    @Environment(\.settingsNavigationHandler) private var settingsHandler

    public var body: some View {
        NavigationStack(path: $path) {
            content($path)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        // A plain button: the toolbar already draws the glass circle
                        // (wrapping `GlassIconButton` here would add a second outline).
                        Button {
                            settingsHandler.openSettings()
                        } label: {
                            Image(icon: Icons.AppUI.settings, weight: .bold)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(AppColors.Text.primary)
                        }
                        .accessibilityLabel(Text(Strings.Common.settings))
                        .accessibilityIdentifier(UITestIdentifiers.Navigation.settingsButton)
                    }
                }
        }
    }

    // MARK: - Private variables

    @State private var path = NavigationPath()

    private let content: ContentBuilder
}
