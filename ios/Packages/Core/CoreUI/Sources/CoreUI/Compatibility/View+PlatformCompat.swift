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
    /// Shows `content` in a popover anchored to this view.
    ///
    /// A tap outside the popover closes it only when `canDismiss` returns true; otherwise
    /// `onDismissAttempt` runs. On Android `content` is a sheet instead, at medium or large height, and
    /// `canDismiss` isn't asked: SkipUI offers popovers only on tab content.
    func anchoredPopover<Content: View>(
        isPresented: Binding<Bool>,
        canDismiss: @escaping () -> Bool,
        onDismissAttempt: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if os(Android)
        sheet(isPresented: isPresented) {
            content()
                .presentationDetents([.medium, .large])
        }
        #else
        background(
            PopoverPresenter(
                isPresented: isPresented,
                canDismiss: canDismiss,
                onDismissAttempt: onDismissAttempt,
                content: content
            )
        )
        #endif
    }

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
}

#if os(Android)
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
