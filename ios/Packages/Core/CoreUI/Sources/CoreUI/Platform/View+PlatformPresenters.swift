import SwiftUI
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

public extension View {
    /// Presents the system share sheet for `fileURL` while `isPresented` is `true`.
    ///
    /// Nothing is presented while `fileURL` is `nil`. When the sheet closes, `onComplete` gets whether the user
    /// shared the file, and `isPresented` becomes `false`.
    func shareFileSheet(
        fileURL: URL?,
        isPresented: Binding<Bool>,
        onComplete: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        modifier(PlatformPresenterModifier { presenters in
            if let fileURL {
                presenters.shareSheet(fileURL: fileURL, isPresented: isPresented, onComplete: onComplete)
            }
        })
    }

    /// Presents the system share sheet for `item`'s file while it isn't `nil`, and sets it to `nil` when the sheet
    /// closes.
    ///
    /// `onComplete` gets whether the user shared the file and runs before `item` is cleared.
    func shareFileSheet(
        item: Binding<URL?>,
        onComplete: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        shareFileSheet(
            fileURL: item.wrappedValue,
            isPresented: Binding(
                get: { item.wrappedValue != nil },
                set: { if !$0 { item.wrappedValue = nil } }
            ),
            onComplete: onComplete
        )
    }

    /// Presents the system picker that moves `item`'s file to a location the user chooses, while `item` isn't `nil`.
    ///
    /// `onExported` receives the file's new URL. `item` becomes `nil` when the picker closes.
    func exportFileSheet(
        item: Binding<URL?>,
        onExported: @escaping (URL) -> Void
    ) -> some View {
        modifier(PlatformPresenterModifier { presenters in
            presenters.exportPicker(item: item, onExported: onExported)
        })
    }

    // The document pickers take `UTType`s, which Android lacks; its pickers come with the Android screens.
    #if canImport(UniformTypeIdentifiers)
    /// Presents the system picker for opening one document of `contentTypes` in place, while `isPresented` is `true`.
    func openDocumentSheet(
        isPresented: Binding<Bool>,
        contentTypes: [UTType],
        onPick: @escaping (URL) -> Void
    ) -> some View {
        modifier(PlatformPresenterModifier { presenters in
            presenters.openPicker(contentTypes: contentTypes, isPresented: isPresented, onPick: onPick)
        })
    }

    /// Presents a full-screen document browser for opening one document of `contentTypes`, while `isPresented` is
    /// `true`.
    ///
    /// A tap on a document asks `confirmation` first; `onOpen` runs only after the user confirms.
    func documentBrowserSheet(
        isPresented: Binding<Bool>,
        contentTypes: [UTType],
        confirmation: DocumentOpenConfirmation,
        onOpen: @escaping (URL) -> Void
    ) -> some View {
        modifier(PlatformPresenterModifier { presenters in
            presenters.documentBrowser(
                contentTypes: contentTypes,
                confirmation: confirmation,
                isPresented: isPresented,
                onOpen: onOpen
            )
        })
    }
    #endif

    /// Presents `content` as a popover anchored to this view, on iPhone too, while `isPresented` is `true`.
    ///
    /// While `canDismiss()` is `false`, a tap outside the popover runs `onDismissAttempt` and the popover stays.
    /// `content` is built in a new presentation: pass any environment it needs explicitly. Without Android
    /// presenters, Android shows `content` in a sheet at medium or large height and doesn't ask `canDismiss`:
    /// SkipUI offers popovers only on tab content.
    func anchoredPopover(
        isPresented: Binding<Bool>,
        canDismiss: @escaping () -> Bool,
        onDismissAttempt: @escaping () -> Void,
        content: @escaping () -> some View
    ) -> some View {
        modifier(PlatformPresenterModifier { presenters in
            presenters.anchoredPopover(
                isPresented: isPresented,
                canDismiss: canDismiss,
                onDismissAttempt: onDismissAttempt
            ) {
                AnyView(content())
            }
        })
    }
}

// MARK: - Platform Presenter Modifier

/// Puts the view a ``PlatformPresenters`` method returns into the background, where it presents from.
private struct PlatformPresenterModifier<Presenter: View>: ViewModifier {
    // MARK: - Public Variables

    @ViewBuilder let presenter: (any PlatformPresenters) -> Presenter

    // MARK: - Public Methods

    func body(content: Content) -> some View {
        content.background(presenter(platformPresenters))
    }

    // MARK: - Private Variables

    @Environment(\.platformPresenters)
    private var platformPresenters
}
