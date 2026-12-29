import Assets
import SwiftUI

/// Base navigation screen with common navigation structure
/// Provides NavigationView with inline title display mode.
public struct BaseNavigationScreen<Content: View>: View {

    public typealias ContentBuilder = (Binding<NavigationPath>) -> Content

    /// Which leading button the navigation bar shows on the root of the stack.
    public enum LeadingButtonStyle {
        case chevron
        case close
    }

    // MARK: - Constructors

    public init(
        @ViewBuilder content: @escaping ContentBuilder,
        leadingButtonStyle: LeadingButtonStyle = .chevron
    ) {
        self.content = content
        self.leadingButtonStyle = leadingButtonStyle
    }

    // MARK: - Public Methods

    public var body: some View {
        NavigationStack(path: $path) {
            content($path)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        if leadingButtonStyle == .close {
                            CloseButton(action: { dismiss() }, tint: AppColors.Text.primary)
                        } else {
                            Button {
                                dismiss()
                            } label: {
                                Image(icon: Icons.AppUI.chevronLeft)
                            }
                        }
                    }
                }
        }
        #if !os(Android)
        .overlayPreferenceValue(OverlayContentPreferenceKey.self) { value in
            value
        }
        #endif
    }

    // MARK: - Private variables

    @State private var path = NavigationPath()
    
    @Environment(\.dismiss) private var dismiss

    private let content: ContentBuilder
    private let leadingButtonStyle: LeadingButtonStyle
}
