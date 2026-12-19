import SwiftUI

struct ShadowOverlay<Content: View>: View {
    
    public typealias ContentBuilder = () -> Content

    // MARK: - Constructors

    init(@ViewBuilder content: @escaping ContentBuilder, onClose: @escaping () -> Void) {
        self.content = content
        self.onClose = onClose
    }

    // MARK: - Public Methods

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColors.Background.dimming
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    onClose()
                }

            content()
        }
        .ignoresSafeArea()
        .transition(.opacity)
    }
    
    // MARK: - Private Variables

    private let onClose: () -> Void
    private let content: ContentBuilder
    
}

public extension View {
    func shadowOverlay(onClose: @escaping () -> Void) -> some View {
        ShadowOverlay(content: { self }, onClose: onClose)
    }
}
