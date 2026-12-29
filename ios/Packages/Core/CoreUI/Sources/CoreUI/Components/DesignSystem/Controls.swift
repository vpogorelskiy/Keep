import Assets
import SwiftUI

// MARK: - Capsule segmented control

/// Capsule segmented control with 2 or 3 segments (Expense / Income, Grid / List).
public struct CapsuleSegmentedControl<Value: Hashable>: View {
    public struct Segment {
        let value: Value
        let title: String

        public init(_ value: Value, title: String) {
            self.value = value
            self.title = title
        }
    }

    @Binding private var selection: Value
    private let segments: [Segment]

    @MatchedGeometryNamespace private var thumbNamespace

    public init(selection: Binding<Value>, segments: [Segment]) {
        self._selection = selection
        self.segments = segments
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(segments, id: \.value) { segment in
                let isSelected = segment.value == selection
                Button {
                    withAnimation(.snappy) { selection = segment.value }
                } label: {
                    Text(segment.title)
                        .font(AppFonts.control)
                        .foregroundStyle(AppColors.Text.primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: SegmentedControlConstants.height - 2 * SegmentedControlConstants.inset)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(AppColors.Control.thumb)
                                    .shadow(color: .black.opacity(SegmentedControlConstants.thumbShadowOpacity), radius: SegmentedControlConstants.thumbShadowRadius, y: 1)
                                    .matchedGeometryEffect(id: "thumb", in: thumbNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SegmentedControlConstants.inset)
        .frame(minHeight: SegmentedControlConstants.height)
        .background(AppColors.Control.track, in: Capsule())
        // One container with the segments as children: an identifier set by the caller names the
        // control instead of being copied onto every segment.
        .accessibilityElement(children: .contain)
    }
}

/// Outside the generic control: generic types can't have static stored properties.
private enum SegmentedControlConstants {
    /// Below the 44pt touch target on purpose, like the system segmented control (see DESIGN_TOKENS.md).
    static let height: CGFloat = 36
    static let inset: CGFloat = 2
    static let thumbShadowOpacity: Double = 0.12
    static let thumbShadowRadius: CGFloat = 3
}

// MARK: - Period switcher

/// Previous / next period with the current period's title ("October 2026").
///
/// The title can run an action (`onTitleTap`) or open a menu (`titleMenu`, e.g. Day / Month / Year).
/// Periods without arrows (Custom, All time) show a small down-chevron after the title instead.
/// A long title shrinks to fit on one line.
public struct PeriodSwitcher: View {
    /// Accessibility identifiers for UI tests.
    public struct Identifiers {
        let title: String?
        let previous: String?
        let next: String?

        public init(title: String? = nil, previous: String? = nil, next: String? = nil) {
            self.title = title
            self.previous = previous
            self.next = next
        }
    }

    private let title: String
    private let titleAccessibilityLabel: String?
    private let previousLabel: String
    private let nextLabel: String
    private let canGoNext: Bool
    private let showsArrows: Bool
    private let identifiers: Identifiers
    private let onPrevious: () -> Void
    private let onNext: () -> Void
    private let onTitleTap: (() -> Void)?
    private let titleMenu: AnyView?

    public init(
        title: String,
        previousLabel: String,
        nextLabel: String,
        canGoNext: Bool = true,
        identifiers: Identifiers = Identifiers(),
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onTitleTap: (() -> Void)? = nil
    ) {
        self.title = title
        self.titleAccessibilityLabel = nil
        self.previousLabel = previousLabel
        self.nextLabel = nextLabel
        self.canGoNext = canGoNext
        self.showsArrows = true
        self.identifiers = identifiers
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onTitleTap = onTitleTap
        self.titleMenu = nil
    }

    /// The title opens a menu built by `titleMenu`.
    /// - Parameters:
    ///   - titleAccessibilityLabel: VoiceOver's reading of the title when it differs (a range of days).
    ///   - showsArrows: `false` removes the arrows (also for VoiceOver and UI tests) and shows a
    ///     down-chevron after the title.
    public init<MenuContent: View>(
        title: String,
        titleAccessibilityLabel: String? = nil,
        previousLabel: String,
        nextLabel: String,
        canGoNext: Bool = true,
        showsArrows: Bool = true,
        identifiers: Identifiers = Identifiers(),
        onPrevious: @escaping () -> Void,
        onNext: @escaping () -> Void,
        @ViewBuilder titleMenu: () -> MenuContent
    ) {
        self.title = title
        self.titleAccessibilityLabel = titleAccessibilityLabel
        self.previousLabel = previousLabel
        self.nextLabel = nextLabel
        self.canGoNext = canGoNext
        self.showsArrows = showsArrows
        self.identifiers = identifiers
        self.onPrevious = onPrevious
        self.onNext = onNext
        self.onTitleTap = nil
        self.titleMenu = AnyView(titleMenu())
    }

    public var body: some View {
        HStack(spacing: 0) {
            if showsArrows {
                arrow(Icons.DesignSystem.chevronLeft, label: previousLabel, action: onPrevious)
                    .optionalAccessibilityIdentifier(identifiers.previous)
            }
            titleView
                .optionalAccessibilityIdentifier(identifiers.title)
            if showsArrows {
                arrow(Icons.DesignSystem.chevronRight, label: nextLabel, action: onNext)
                    .disabled(!canGoNext)
                    .opacity(canGoNext ? 1 : Constants.disabledOpacity)
                    .optionalAccessibilityIdentifier(identifiers.next)
            }
        }
        .frame(minHeight: Size.touchTarget)
        .background(AppColors.Background.surface, in: Capsule())
    }

    @ViewBuilder
    private var titleView: some View {
        if let titleMenu {
            Menu {
                titleMenu
            } label: {
                titleText
            }
            .buttonStyle(.plain)
            .optionalAccessibilityLabel(titleAccessibilityLabel)
        } else {
            Button {
                onTitleTap?()
            } label: {
                titleText
            }
            .buttonStyle(.plain)
            .disabled(onTitleTap == nil)
        }
    }

    private var titleText: some View {
        HStack(spacing: Constants.indicatorSpacing) {
            Text(title)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
                .lineLimit(1)
                .minimumScaleFactor(Constants.minimumTitleScale)
            if !showsArrows {
                Image(icon: Icons.DesignSystem.chevronDown, weight: .bold)
                    .font(AppFonts.caption.weight(.semibold))
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, showsArrows ? 0 : Constants.titlePadding)
        .frame(maxWidth: .infinity, minHeight: Size.touchTarget)
        .contentShape(Rectangle())
    }

    private enum Constants {
        static let disabledOpacity: Double = 0.3
        /// The full date format between the arrows still fits a 375 pt screen (Penpot: 9.5 / 17 pt).
        static let minimumTitleScale: CGFloat = 0.5
        static let indicatorSpacing: CGFloat = 6
        /// Without arrows the capsule hugs the title (Penpot "Period Switcher — States").
        static let titlePadding: CGFloat = 20
    }
}

// MARK: - Private Methods

private extension PeriodSwitcher {
    func arrow(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(icon: icon, weight: .bold)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.accent)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Inline search field

/// Search field inside a list (Categories, Parent picker, Icon picker).
public struct InlineSearchField: View {
    @Binding private var text: String
    private let placeholder: String
    private let clearLabel: String
    private let fieldAccessibilityIdentifier: String?
    private let focusOnAppear: Bool
    private let onSubmit: (() -> Void)?
    @FocusState private var isFocused: Bool

    /// - Parameters:
    ///   - fieldAccessibilityIdentifier: set on the text field itself (UI tests type into it).
    ///   - focusOnAppear: focuses the field when it appears (pickers that open for typing).
    ///   - onSubmit: the keyboard's return key.
    public init(
        text: Binding<String>,
        placeholder: String,
        clearLabel: String,
        fieldAccessibilityIdentifier: String? = nil,
        focusOnAppear: Bool = false,
        onSubmit: (() -> Void)? = nil
    ) {
        self._text = text
        self.placeholder = placeholder
        self.clearLabel = clearLabel
        self.fieldAccessibilityIdentifier = fieldAccessibilityIdentifier
        self.focusOnAppear = focusOnAppear
        self.onSubmit = onSubmit
    }

    public var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(icon: Icons.DesignSystem.search)
                .foregroundStyle(AppColors.Text.secondary)
                .accessibilityHidden(true)
            TextField(placeholder, text: $text)
                .plainTextField()
                .font(AppFonts.body)
                .autocorrectionDisabled()
                .focused($isFocused)
                .submitLabel(.done)
                .onSubmit { onSubmit?() }
                .optionalAccessibilityIdentifier(fieldAccessibilityIdentifier)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(icon: Icons.DesignSystem.clear)
                        .foregroundStyle(AppColors.Text.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clearLabel)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .frame(minHeight: Size.iconContainer)
        .background(AppColors.Control.track, in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
        .onAppear {
            if focusOnAppear { isFocused = true }
        }
    }
}

// MARK: - Screen search bar

/// A screen's search bar while search is active (Transactions); place it with `screenSearchBar(isPresented:bar:)`.
///
/// On iOS it has a separate glass ✕ that ends search. On Android it is Material's search bar, with a back
/// button inside the field. The clear button only empties the query.
public struct ScreenSearchBar: View {
    /// Accessibility identifiers for UI tests.
    public struct Identifiers {
        let field: String?
        let clear: String?
        let close: String?

        public init(field: String? = nil, clear: String? = nil, close: String? = nil) {
            self.field = field
            self.clear = clear
            self.close = close
        }
    }

    @Binding private var text: String
    private let placeholder: String
    private let clearLabel: String
    private let closeLabel: String
    private let isFocused: FocusState<Bool>.Binding?
    private let identifiers: Identifiers
    private let onClose: () -> Void

    /// - Parameter isFocused: lets the owner focus the field when search opens.
    public init(
        text: Binding<String>,
        placeholder: String,
        clearLabel: String,
        closeLabel: String,
        isFocused: FocusState<Bool>.Binding? = nil,
        identifiers: Identifiers = Identifiers(),
        onClose: @escaping () -> Void
    ) {
        self._text = text
        self.placeholder = placeholder
        self.clearLabel = clearLabel
        self.closeLabel = closeLabel
        self.isFocused = isFocused
        self.identifiers = identifiers
        self.onClose = onClose
    }

    public var body: some View {
        #if os(Android)
        HStack(spacing: 0) {
            Button(action: onClose) {
                Image(icon: Icons.DesignSystem.chevronLeft, weight: .bold)
                    .foregroundStyle(AppColors.Text.primary)
                    .frame(width: Constants.height, height: Constants.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeLabel)
            .optionalAccessibilityIdentifier(identifiers.close)
            field
        }
        .padding(.trailing, text.isEmpty ? Spacing.md : Spacing.xxs)
        .frame(minHeight: Constants.height)
        .background(AppColors.Background.surfaceRaised, in: Capsule())
        .onSystemBack(perform: onClose)
        #else
        HStack(spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                Image(icon: Icons.DesignSystem.search, weight: .bold)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityHidden(true)
                field
            }
            .padding(.leading, Spacing.md)
            .padding(.trailing, text.isEmpty ? Spacing.md : Spacing.xxs)
            .frame(minHeight: Constants.height)
            .glassBackground(in: Capsule())

            Button(action: onClose) {
                Image(icon: Icons.DesignSystem.close, weight: .bold)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.Text.primary)
                    .frame(width: Constants.height, height: Constants.height)
                    .glassBackground(in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(closeLabel)
            .optionalAccessibilityIdentifier(identifiers.close)
        }
        #endif
    }

    @ViewBuilder private var field: some View {
        TextField(placeholder, text: $text)
            .plainTextField()
            .font(AppFonts.body)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .focused(optional: isFocused)
            .optionalAccessibilityIdentifier(identifiers.field)
        if !text.isEmpty {
            Button {
                text = ""
            } label: {
                Image(icon: Icons.DesignSystem.clear)
                    .foregroundStyle(AppColors.Text.tertiary)
                    .frame(minWidth: Size.touchTarget, minHeight: Size.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(clearLabel)
            .optionalAccessibilityIdentifier(identifiers.clear)
        }
    }

    private enum Constants {
        static let height: CGFloat = 48
    }
}

private extension View {
    @ViewBuilder
    func focused(optional binding: FocusState<Bool>.Binding?) -> some View {
        if let binding {
            focused(binding)
        } else {
            self
        }
    }
}
