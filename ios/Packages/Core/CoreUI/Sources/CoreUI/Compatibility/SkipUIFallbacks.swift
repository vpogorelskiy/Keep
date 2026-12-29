#if os(Android)
import Assets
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

    /// Does nothing: Compose gives the space in a stack to its children in order.
    func layoutPriority(_ value: Double) -> some View {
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

    /// Does nothing: `Grid`'s stand-in has no columns.
    func gridColumnAlignment(_ guide: HorizontalAlignment) -> some View {
        self
    }
}

/// Stand-in for SwiftUI's grid: rows under each other, without shared columns.
///
/// Columns line up only when the cells take care of it: a first cell that fills the row, or cells of equal width.
public struct Grid<Content: View>: View {
    // MARK: - Constructors

    public init(
        alignment: Alignment = .center,
        horizontalSpacing: CGFloat? = nil,
        verticalSpacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(alignment: alignment.horizontal, spacing: verticalSpacing) {
            content
        }
        .environment(\.gridColumnSpacing, horizontalSpacing)
    }

    // MARK: - Private Variables

    private let alignment: Alignment
    private let horizontalSpacing: CGFloat?
    private let verticalSpacing: CGFloat?
    private let content: Content
}

/// Stand-in for SwiftUI's grid row: its cells side by side, with the grid's spacing.
public struct GridRow<Content: View>: View {
    // MARK: - Constructors

    public init(
        alignment: VerticalAlignment? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.alignment = alignment ?? .center
        self.content = content()
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(alignment: alignment, spacing: spacing) {
            content
        }
    }

    // MARK: - Private Variables

    @Environment(\.gridColumnSpacing)
    private var spacing
    private let alignment: VerticalAlignment
    private let content: Content
}

private struct GridColumnSpacingKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private extension EnvironmentValues {
    /// The space between the cells of the enclosing `Grid`'s rows.
    var gridColumnSpacing: CGFloat? {
        get { self[GridColumnSpacingKey.self] }
        set { self[GridColumnSpacingKey.self] = newValue }
    }
}

/// Stand-in for SwiftUI's empty state: the label's icon over its title and an optional description and actions.
public struct ContentUnavailableView: View {
    // MARK: - Constructors

    public init(@ViewBuilder label: () -> Label<Text, Image>) {
        self.label = label()
        description = nil
        actions = nil
    }

    public init(
        @ViewBuilder label: () -> Label<Text, Image>,
        @ViewBuilder description: () -> Text
    ) {
        self.label = label()
        self.description = description()
        actions = nil
    }

    public init<Actions: View>(
        @ViewBuilder label: () -> Label<Text, Image>,
        @ViewBuilder description: () -> Text,
        @ViewBuilder actions: () -> Actions
    ) {
        self.label = label()
        self.description = description()
        self.actions = AnyView(actions())
    }

    // MARK: - UI Structure

    public var body: some View {
        VStack(spacing: 12) {
            label
                .labelStyle(.iconOnly)
                .font(.largeTitle)
            label
                .labelStyle(.titleOnly)
                .font(.headline)
            if let description {
                description
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xl)
            }
            if let actions {
                actions
            }
        }
        .foregroundStyle(AppColors.Text.secondary)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Public Methods

    /// Shows the searched text with a magnifier; SkipUI has no localized "no results" copy to use.
    public static func search(text: String) -> ContentUnavailableView {
        ContentUnavailableView { Label(text, icon: Icons.DesignSystem.search) }
    }

    // MARK: - Private Variables

    private let label: Label<Text, Image>
    private let description: Text?
    private let actions: AnyView?
}
#endif
