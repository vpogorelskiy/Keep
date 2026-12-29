import Assets
import SwiftUI

// Helpers for SwiftUI API that SkipUI marks unavailable, declares ambiguously or draws differently. Shared views
// call these instead of checking the platform; each doc says what Android does. Same-name stand-ins for API
// SkipUI lacks entirely are in SkipUIFallbacks.swift.

public extension InsettableShape {
    /// Strokes the outline inside the shape's bounds, as `strokeBorder(_:lineWidth:)` does.
    ///
    /// SkipUI declares `strokeBorder(_:lineWidth:)` twice, which makes the call ambiguous, so it is built from
    /// `inset(by:)` and `stroke(_:lineWidth:)` on both platforms.
    func strokeInside<S: ShapeStyle>(
        _ content: S,
        lineWidth: CGFloat
    ) -> some View {
        inset(by: lineWidth / 2).stroke(content, lineWidth: lineWidth)
    }
}

public extension View {
    /// Sets the calendar that date pickers and formatters in this view read.
    ///
    /// Does nothing on Android, where SkipUI's environment has no calendar: pickers follow the device's.
    func environmentCalendar(_ calendar: Calendar) -> some View {
        #if os(Android)
        self
        #else
        environment(\.calendar, calendar)
        #endif
    }

    /// Fills a sheet, or a screen pushed in one, with the sheet color.
    ///
    /// On Android it also colors the navigation bar, which SkipUI would fill with the color of a full screen.
    func sheetBackground() -> some View {
        #if os(Android)
        background(AppColors.Background.sheet)
            .toolbarBackground(AppColors.Background.sheet, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        #else
        background(AppColors.Background.sheet)
        #endif
    }

    /// Sets a sheet's corner radius.
    ///
    /// Does nothing on Android, where SkipUI rounds every sheet the same way.
    func sheetCornerRadius(_ radius: CGFloat) -> some View {
        #if os(Android)
        self
        #else
        presentationCornerRadius(radius)
        #endif
    }

    /// Takes the width a row has left, with the text at its leading edge.
    ///
    /// On Android a spacer takes the width: SkipUI loses a text's baseline once a frame wraps it, and the row's
    /// other texts would no longer line up with it.
    @ViewBuilder
    func fillsRowLeading() -> some View {
        #if os(Android)
        self
        Spacer(minLength: 0)
        #else
        frame(maxWidth: .infinity, alignment: .leading)
        #endif
    }

    /// Centres a title drawn in a `.principal` toolbar item.
    ///
    /// iOS does it itself. SkipUI puts the item after the leading button, so on Android it takes the bar's width
    /// and leaves as much room on its right as that button takes on its left.
    func centeredInTopBar() -> some View {
        #if os(Android)
        frame(maxWidth: .infinity)
            .padding(.trailing, TopBarMetrics.buttonWidth)
        #else
        self
        #endif
    }

    /// Offers extra actions to screen readers, as `accessibilityActions(_:)` does.
    ///
    /// Does nothing on Android, where SkipUI marks them unavailable: offer the same actions some other way too.
    func screenReaderActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        #if os(Android)
        self
        #else
        accessibilityActions(content)
        #endif
    }

    /// Where a screen reader's double tap lands, in the view's own coordinates.
    ///
    /// Does nothing on Android, where SkipUI marks `accessibilityActivationPoint(_:)` unavailable.
    func screenReaderTapPoint(_ point: CGPoint) -> some View {
        #if os(Android)
        self
        #else
        accessibilityActivationPoint(point)
        #endif
    }

    /// Shows a list's delete and reorder controls while `isEditing`.
    ///
    /// Does nothing on Android, where SkipUI's lists have no edit mode: rows always delete with a swipe and move
    /// after a long press.
    func listEditing(_ isEditing: Bool) -> some View {
        #if os(Android)
        self
        #else
        environment(\.editMode, .constant(isEditing ? .active : .inactive))
        #endif
    }
}

#if os(Android)
private enum TopBarMetrics {
    /// What a leading button takes: Material's 4 pt inset and a 16 pt glyph with SkipUI's 12 pt on both sides.
    static let buttonWidth: CGFloat = 44
}

/// Stands in for `@Namespace`, whose initializer SkipUI marks unavailable.
///
/// Its only use is `matchedGeometryEffect(id:in:)`, which does nothing on Android.
@propertyWrapper
public struct MatchedGeometryNamespace {
    /// The namespace's identity; all of them are equal on Android.
    public struct ID: Hashable {}

    // MARK: - Public Variables

    public var wrappedValue: ID {
        ID()
    }

    // MARK: - Constructors

    public init() {}
}
#else
/// The namespace that `matchedGeometryEffect(id:in:)` matches views in: SwiftUI's `@Namespace`.
///
/// On Android it is a stand-in, because SkipUI marks `Namespace`'s initializer unavailable.
public typealias MatchedGeometryNamespace = Namespace
#endif

extension Font {
    /// The font with tabular digits, so amounts line up.
    ///
    /// SkipUI's `Font` has no `monospacedDigit()`: on Android digits stay proportional.
    var tabularDigits: Font {
        #if os(Android)
        self
        #else
        monospacedDigit()
        #endif
    }
}

/// Spoken announcements for screen readers.
public enum AccessibilityAnnouncement {
    /// Asks VoiceOver to read `message` now.
    ///
    /// Does nothing on Android: SkipUI has no `AccessibilityNotification`, and TalkBack would need a live region.
    @MainActor
    public static func post(_ message: String) {
        #if !os(Android)
        AccessibilityNotification.Announcement(message).post()
        #endif
    }
}
