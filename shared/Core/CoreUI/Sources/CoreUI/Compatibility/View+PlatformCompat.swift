import Assets
#if os(Android)
import CoreUtilities
#endif
import SwiftUI

// Helpers for SwiftUI API that SkipUI marks unavailable, declares ambiguously or draws differently. Shared views
// call these instead of checking the platform; each doc says what Android does. Same-name stand-ins for API
// SkipUI lacks entirely are in SkipUIFallbacks.swift.

public extension VerticalAlignment {
    /// The first text baseline, for a row with a cell that stacks texts.
    ///
    /// On Android the center: SkipUI loses a text's baseline inside a `ZStack` and would align the tops.
    static var stackedTextBaseline: VerticalAlignment {
        #if os(Android)
        .center
        #else
        .firstTextBaseline
        #endif
    }
}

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

/// Runs `body` with animations off for the changes it makes.
///
/// On Android it only runs `body`: SkipUI has no `withTransaction`, and animates a change only when asked to.
public func withoutAnimation<Result>(_ body: () throws -> Result) rethrows -> Result {
    #if os(Android)
    try body()
    #else
    try withTransaction(Transaction(animation: nil), body)
    #endif
}

public extension View {
    /// Sets the calendar that date pickers and formatters in this view read.
    ///
    /// On Android, where SkipUI's environment has no calendar, only ``GraphicalDayPicker`` reads it.
    func environmentCalendar(_ calendar: Calendar) -> some View {
        #if os(Android)
        environment(\.pickerCalendar, calendar)
        #else
        environment(\.calendar, calendar)
        #endif
    }

    /// Names a swipe action for the UI tests from inside its label.
    ///
    /// SkipUI draws a swipe action from the button's label only, so an identifier on the button is lost on Android.
    /// On iOS this does nothing: there the button's own identifier is the one.
    @ViewBuilder
    func swipeLabelAccessibilityIdentifier(_ identifier: String?) -> some View {
        #if os(Android)
        optionalAccessibilityIdentifier(identifier)
        #else
        self
        #endif
    }

    /// Lets the person select and copy the text in this view.
    ///
    /// On Android the text can't be selected: SkipUI has no `textSelection(_:)`.
    func selectableText() -> some View {
        #if os(Android)
        self
        #else
        textSelection(.enabled)
        #endif
    }

    /// Fills a sheet, or a screen pushed in one, with the sheet color.
    ///
    /// On Android it also colors the navigation bar, which SkipUI would fill with a color of its own. Inside
    /// ``fullScreenBackground()`` both get the color of a full screen.
    func sheetBackground() -> some View {
        #if os(Android)
        modifier(SheetBackgroundModifier())
        #else
        background(AppColors.Background.sheet)
        #endif
    }

    /// Gives screens with ``sheetBackground()`` the color of a full screen, where Android shows them outside a sheet.
    ///
    /// A sheet opened from one of them has the sheet color again, through ``sheetEdgeBackground()``. Does nothing on iOS.
    func fullScreenBackground() -> some View {
        #if os(Android)
        environment(\.sheetBackgroundColor, AppColors.Background.grouped)
        #else
        self
        #endif
    }

    /// Gives everything SkipUI draws in a sheet the sheet color: navigation stacks, bars and the edge below them.
    ///
    /// Screens with ``sheetBackground()`` get it back too, when the sheet opens from ``fullScreenBackground()``. Apply it to
    /// the view right inside `.sheet`: SkipUI looks for the edge color only there. Does nothing on iOS.
    func sheetEdgeBackground() -> some View {
        #if os(Android)
        environment(\.sheetBackgroundColor, AppColors.Background.sheet)
            .composeModifier { MaterialSheetSurface() }
            .presentationBackground(AppColors.Background.sheet)
        #else
        self
        #endif
    }

    /// The app's red on a destructive swipe button.
    ///
    /// iOS colors it by its role; SkipUI fills it with plain red.
    func destructiveSwipeTint() -> some View {
        #if os(Android)
        tint(AppColors.Money.negative)
        #else
        self
        #endif
    }

    /// Sets the heights a sheet can rest at, with the current one in `selection`.
    ///
    /// On Android the sheet stays at `androidDetent`, whatever `selection` is.
    func sheetDetents(
        _ detents: Set<PresentationDetent>,
        selection: Binding<PresentationDetent>,
        androidDetent: PresentationDetent
    ) -> some View {
        #if os(Android)
        presentationDetents([androidDetent])
        #else
        presentationDetents(detents, selection: selection)
        #endif
    }

    /// Sets the heights a sheet can rest at.
    ///
    /// On Android the sheet stays at `androidDetent`: SkipUI can't resize a sheet, and would take any one of `detents`.
    func sheetDetents(
        _ detents: Set<PresentationDetent>,
        androidDetent: PresentationDetent
    ) -> some View {
        #if os(Android)
        presentationDetents([androidDetent])
        #else
        presentationDetents(detents)
        #endif
    }

    /// Draws a control, such as a spinner, at the smallest size.
    ///
    /// Does nothing on Android, where SkipUI marks `controlSize(_:)` unavailable.
    func miniControlSize() -> some View {
        #if os(Android)
        self
        #else
        controlSize(.mini)
        #endif
    }

    /// Keeps a sheet's content at its full height while the sheet is still shorter. Apply it after measuring the content.
    ///
    /// Only Android needs it: SkipUI squeezes the content into the first height, and measuring that would keep the
    /// sheet too short.
    func keepsHeightInSheet() -> some View {
        #if os(Android)
        fixedSize(horizontal: false, vertical: true)
        #else
        self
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

    /// Sets the space between a list's sections.
    ///
    /// Does nothing on Android, where SkipUI's spacing is fixed.
    func sectionSpacing(_ spacing: CGFloat) -> some View {
        #if os(Android)
        self
        #else
        listSectionSpacing(spacing)
        #endif
    }

    /// Sets the color of a list row's separators.
    ///
    /// Does nothing on Android, where SkipUI draws every separator in the Material theme's color.
    func rowSeparatorTint(_ color: Color) -> some View {
        #if os(Android)
        self
        #else
        listRowSeparatorTint(color)
        #endif
    }

    /// Sets the smallest height of a list's rows.
    ///
    /// Does nothing on Android, where SkipUI's minimum is fixed.
    func minListRowHeight(_ height: CGFloat) -> some View {
        #if os(Android)
        self
        #else
        environment(\.defaultMinListRowHeight, height)
        #endif
    }

    /// Adds a search field under the navigation bar that stays visible while the content scrolls.
    ///
    /// On Android SkipUI places the field itself, also under the bar.
    func pinnedSearchField(
        text: Binding<String>,
        isPresented: Binding<Bool>,
        prompt: String
    ) -> some View {
        #if os(Android)
        searchable(text: text, isPresented: isPresented, prompt: prompt)
        #else
        searchable(
            text: text,
            isPresented: isPresented,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: prompt
        )
        #endif
    }

    /// Adds a search field under the navigation bar that stays visible while the content scrolls.
    ///
    /// On Android SkipUI places the field itself, also under the bar.
    func pinnedSearchField(
        text: Binding<String>,
        prompt: String
    ) -> some View {
        #if os(Android)
        searchable(text: text, prompt: prompt)
        #else
        searchable(
            text: text,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: prompt
        )
        #endif
    }

    /// Leaves a text field's box to the view around it, as SwiftUI does by default.
    ///
    /// On Android this removes Material's outline and padding, which SkipUI draws around every field.
    func plainTextField() -> some View {
        #if os(Android)
        textFieldStyle(.plain)
            .textFieldContentPadding(top: 0, leading: 0, bottom: 0, trailing: 0)
        #else
        self
        #endif
    }

    /// Shows or hides the separators above and below a list row.
    ///
    /// On Android a row draws only the separator below it, so `above` has no effect: SkipUI ignores the edge and
    /// would hide the lower one too.
    func rowSeparators(
        above: Visibility,
        below: Visibility
    ) -> some View {
        #if os(Android)
        listRowSeparator(below)
        #else
        listRowSeparator(below, edges: .bottom)
            .listRowSeparator(above, edges: .top)
        #endif
    }

    /// Lets a list whose rows draw their own cards use its full width.
    ///
    /// On Android the grouped style insets the rows whatever the content margins are, so the list is plain there.
    func cardListStyle() -> some View {
        #if os(Android)
        listStyle(.plain)
        #else
        listStyle(.insetGrouped)
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .contentMargins(.top, 0, for: .scrollContent)
        #endif
    }

    /// Gives a list that keeps the system's grouped look the sheet color behind its rows.
    ///
    /// Android only: SkipUI fills a grouped list with a Material color that no token stands for. The rows need
    /// ``systemListRowBackground()``.
    func systemListBackground() -> some View {
        #if os(Android)
        scrollContentBackground(.hidden)
            .sheetBackground()
        #else
        self
        #endif
    }

    /// Gives the row of a list with ``systemListBackground()`` the raised surface color, on Android only.
    func systemListRowBackground() -> some View {
        #if os(Android)
        listRowBackground(AppColors.Background.surfaceRaised)
        #else
        self
        #endif
    }

    /// Opens a menu with `content` on a long press, on Android only.
    ///
    /// Material shows a row's swipe actions there too, where TalkBack finds them. On iOS the swipes are enough.
    @ViewBuilder
    func longPressMenu<MenuContent: View>(@ViewBuilder _ content: () -> MenuContent) -> some View {
        #if os(Android)
        contextMenu { content() }
        #else
        self
        #endif
    }

    /// Draws a text button of a sheet's toolbar as a tonal chip on Android, where the toolbar has no glass around it.
    ///
    /// Does nothing on iOS.
    func toolbarChip() -> some View {
        #if os(Android)
        padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.xs)
            .background(AppColors.Background.surfaceRaised, in: Capsule())
        #else
        self
        #endif
    }

    /// Runs `action` for Android's Back while this view is shown, instead of leaving the screen.
    ///
    /// Does nothing on iOS.
    func onSystemBack(perform action: @escaping () -> Void) -> some View {
        #if os(Android)
        composeModifier { SystemBackModifier(action: action) }
        #else
        self
        #endif
    }

    /// Makes room for the system keyboard, which takes the place of this view on Android.
    ///
    /// Android resizes a sheet above the keyboard and ignores `ignoresSafeArea(.keyboard)`, so an on-screen keypad
    /// would squeeze the rest of a form. Does nothing on iOS, where the keyboard covers it.
    func hiddenBehindKeyboard() -> some View {
        #if os(Android)
        composeModifier { KeyboardHiddenModifier() }
        #else
        self
        #endif
    }

    /// Places a screen's search bar while `isPresented`: above the keyboard, or on Android at the top, instead of
    /// the navigation bar.
    func screenSearchBar<Bar: View>(
        isPresented: Bool,
        @ViewBuilder bar: () -> Bar
    ) -> some View {
        #if os(Android)
        // Over the content, not above it: a list keeps the height of the hidden navigation bar free above its first row,
        // and the search bar with its padding is as tall.
        overlay(alignment: .top) {
            if isPresented {
                bar()
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(AppColors.Background.grouped)
            }
        }
        .toolbar(isPresented ? .hidden : .automatic, for: .navigationBar)
        #else
        safeAreaInset(edge: .bottom, spacing: 0) {
            if isPresented {
                bar()
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.xs)
            }
        }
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

public extension Font {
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

extension View {
    /// Draws a toast in the opposite color scheme on Android, as Material does for a snackbar (`design/android.md`).
    func snackbarColors() -> some View {
        #if os(Android)
        modifier(SnackbarColorsModifier())
        #else
        self
        #endif
    }
}

#if os(Android)
/// The opposite scheme's surface, text and accent are Material's inverse roles.
struct SnackbarColorsModifier: ViewModifier {
    @Environment(\.colorScheme)
    var colorScheme

    func body(content: Content) -> some View {
        content.colorScheme(colorScheme == .dark ? .light : .dark)
    }
}
#endif

/// Spoken announcements for screen readers.
public enum AccessibilityAnnouncement {
    /// Asks VoiceOver or TalkBack to read `message` now.
    @MainActor
    public static func post(_ message: String) {
        #if os(Android)
        ScreenReaderAnnouncer().announce(message)
        #else
        AccessibilityNotification.Announcement(message).post()
        #endif
    }
}

#if os(Android)
extension EnvironmentValues {
    /// The calendar set with `environmentCalendar(_:)`; the device's otherwise.
    var pickerCalendar: Calendar {
        get { self[PickerCalendarKey.self] }
        set { self[PickerCalendarKey.self] = newValue }
    }
}

private struct PickerCalendarKey: EnvironmentKey {
    static var defaultValue: Calendar {
        .app
    }
}

/// Fills a screen and its navigation bar with the color its surroundings ask for.
struct SheetBackgroundModifier: ViewModifier {
    // MARK: - UI Structure

    func body(content: Content) -> some View {
        content
            .background(color)
            .toolbarBackground(color, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }

    // MARK: - Private Variables

    @Environment(\.sheetBackgroundColor)
    private var color
}

extension EnvironmentValues {
    /// What `sheetBackground()` fills a screen with: the sheet color, unless `fullScreenBackground()` changed it.
    var sheetBackgroundColor: Color {
        get { self[SheetBackgroundColorKey.self] }
        set { self[SheetBackgroundColorKey.self] = newValue }
    }
}

private struct SheetBackgroundColorKey: EnvironmentKey {
    static var defaultValue: Color {
        AppColors.Background.sheet
    }
}
#endif
