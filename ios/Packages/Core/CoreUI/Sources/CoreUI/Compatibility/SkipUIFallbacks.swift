#if os(Android)
import SwiftUI

// Stand-ins for view modifiers SkipUI doesn't offer, under SwiftUI's own names, so shared views compile unchanged.
// Each one is a gap: remove it once SkipUI has the modifier. API that SkipUI declares but marks unavailable or
// ambiguous can't be redeclared here; it gets a named helper in View+PlatformCompat.swift.
public extension View {
    /// Does nothing: the view appears in its new place, so a selection thumb fades instead of sliding.
    func matchedGeometryEffect<ID: Hashable>(
        id: ID,
        in namespace: MatchedGeometryNamespace.ID,
        properties: MatchedGeometryProperties = .frame,
        anchor: UnitPoint = .center,
        isSource: Bool = true
    ) -> some View {
        self
    }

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

    /// Does nothing: TalkBack gets the gestures Compose reports, so a row's tap needs no second action.
    func accessibilityAction(_ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void) -> some View {
        self
    }

    /// Does nothing: Material draws no separators around these sections.
    func listSectionSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View {
        self
    }

    /// Does nothing: SkipUI marks every accessibility hint unavailable.
    @_disfavoredOverload
    func accessibilityHint<S: StringProtocol>(_ hint: S) -> some View {
        self
    }

    /// Does nothing: frames can't be read in a named coordinate space.
    func coordinateSpace(name: String) -> some View {
        self
    }

    /// Does nothing: digits stay proportional.
    func monospacedDigit() -> some View {
        self
    }
}

/// Stand-in for SwiftUI's empty state: an icon over a title.
public struct ContentUnavailableView: View {
    private let title: String
    private let systemImage: String

    public init(
        _ title: String,
        systemImage: String
    ) {
        self.title = title
        self.systemImage = systemImage
    }

    /// Shows the searched text with a magnifier; SkipUI has no localized "no results" copy to use.
    public static func search(text: String) -> ContentUnavailableView {
        ContentUnavailableView(text, systemImage: "magnifyingglass")
    }

    public var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
            Text(title)
                .font(.headline)
        }
        .foregroundStyle(AppColors.Text.secondary)
        .frame(maxWidth: .infinity)
    }
}
#endif
