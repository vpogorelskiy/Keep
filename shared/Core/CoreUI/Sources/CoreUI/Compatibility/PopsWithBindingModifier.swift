import SwiftUI

public extension View {
    /// Pops this screen when the binding that pushed it turns `false`; put it on the content of
    /// `navigationDestination(isPresented:)`.
    ///
    /// On iOS SwiftUI does that itself. SkipUI reads the binding only while the screen underneath is redrawn, which
    /// a covered screen isn't.
    func popsWithBinding(_ isPushed: Binding<Bool>) -> some View {
        #if os(Android)
        modifier(PopsWithBindingModifier(isPushed: isPushed))
        #else
        self
        #endif
    }
}

#if os(Android)
struct PopsWithBindingModifier: ViewModifier {
    // MARK: - Public Variables

    // The binding, not its value: this body has to read it to run again when it changes.
    let isPushed: Binding<Bool>

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        content.onChange(of: isPushed.wrappedValue) { _, isPushed in
            // The back button sets the binding too, after the screen has already left.
            if !isPushed, isPresented { dismiss() }
        }
    }

    // MARK: - Private Variables

    @Environment(\.dismiss)
    private var dismiss
    @Environment(\.isPresented)
    private var isPresented
}
#endif
