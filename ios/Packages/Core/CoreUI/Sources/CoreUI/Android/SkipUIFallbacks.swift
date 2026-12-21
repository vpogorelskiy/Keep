#if os(Android)
import SwiftUI

// Stand-ins for view modifiers SkipUI doesn't offer, so shared views compile unchanged. Each one is a gap:
// remove it once SkipUI has the modifier.
public extension View {
    /// Does nothing: taps reach what Compose draws.
    func contentShape<S: Shape>(_ shape: S) -> some View {
        self
    }

    /// Does nothing: TalkBack reads the children as Compose groups them.
    func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View {
        self
    }

    /// Takes a plain string, as SwiftUI does.
    @_disfavoredOverload
    func accessibilityLabel<S: StringProtocol>(_ label: S) -> some View {
        accessibilityLabel(Text(String(label)))
    }

    /// Does nothing: content that fits still scrolls with a stretch.
    func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View {
        self
    }

    /// Does nothing: scrolled content is clipped at the scroll view's edge.
    func scrollClipDisabled(_ disabled: Bool = true) -> some View {
        self
    }

    /// Does nothing: digits stay proportional.
    func monospacedDigit() -> some View {
        self
    }
}
#endif
