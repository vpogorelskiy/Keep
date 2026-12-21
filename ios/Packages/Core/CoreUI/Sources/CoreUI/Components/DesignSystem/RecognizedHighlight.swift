import SwiftUI

public extension View {
    /// Outlines a field that voice input filled in. The outline shows when `isRecognized` becomes
    /// true and fades after a moment; `shape` is the field's own shape (capsule, rounded card).
    func recognizedHighlight<S: InsettableShape>(_ isRecognized: Bool, in shape: S) -> some View {
        modifier(RecognizedHighlight(isRecognized: isRecognized, shape: shape))
    }
}

struct RecognizedHighlight<S: InsettableShape>: ViewModifier {
    let isRecognized: Bool
    let shape: S

    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .overlay {
                shape
                    #if os(Android)
                    // `strokeBorder` is ambiguous in SkipUI.
                    .stroke(AppColors.accent, lineWidth: RecognizedHighlightConstants.lineWidth)
                    #else
                    .strokeBorder(AppColors.accent, lineWidth: RecognizedHighlightConstants.lineWidth)
                    #endif
                    .opacity(isVisible ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .task(id: isRecognized) {
                isVisible = isRecognized
                guard isRecognized,
                      (try? await Task.sleep(for: RecognizedHighlightConstants.visibleDuration)) != nil
                else { return }
                withAnimation(.easeOut(duration: RecognizedHighlightConstants.fadeDuration)) {
                    isVisible = false
                }
            }
    }
}

/// Outside the generic modifier: generic types can't have static stored properties.
private enum RecognizedHighlightConstants {
    static let lineWidth: CGFloat = 1.5
    static let visibleDuration: Duration = .seconds(2)
    static let fadeDuration: Double = 0.6
}
