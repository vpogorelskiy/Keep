#if canImport(os)
import os
#endif
import SwiftUI

/// System presentations that each platform builds from its own UI toolkit.
///
/// Shared screens don't call it directly: they use the modifiers in `View+PlatformPresenters.swift`, which
/// read it from ``SwiftUI/EnvironmentValues/platformPresenters``. Integration puts the platform's implementation
/// into the environment at the app's root (ADR 0082). Every method returns a view that the modifier places in
/// the background of the presenting view; the view presents while its binding is `true`.
@MainActor
public protocol PlatformPresenters {
    /// Returns a view that presents the system share sheet for one file.
    ///
    /// When the sheet closes, the view calls `onComplete` with whether the user shared the file, then sets
    /// `isPresented` to `false`.
    func shareSheet(
        fileURL: URL,
        isPresented: Binding<Bool>,
        onComplete: @escaping (Bool) -> Void
    ) -> AnyView

    /// Returns a view that presents the system picker for saving `item`'s file to a location the user chooses.
    ///
    /// The file is moved, not copied. `onExported` receives the file's new URL, and the view sets `item` to
    /// `nil` when the picker closes. `onFailed` runs when the file couldn't be saved to the chosen location; iOS's
    /// picker saves it itself and reports nothing.
    func exportPicker(
        item: Binding<URL?>,
        onExported: @escaping (URL) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> AnyView

    /// Returns a view that presents the system picker for opening one document in place.
    ///
    /// Android's picker offers every file, not only those of `type`.
    func openPicker(
        type: DocumentType,
        isPresented: Binding<Bool>,
        onPick: @escaping (URL) -> Void
    ) -> AnyView

    /// Returns a view that presents the system picker for reading one file.
    ///
    /// `onPick` gets a copy of the picked file under its own name, which the next pick replaces, or why it
    /// couldn't be read. It doesn't run when the user closes the picker. Only Android uses it: iOS has SwiftUI's
    /// `fileImporter`.
    func importPicker(
        isPresented: Binding<Bool>,
        onPick: @escaping (Result<URL, Error>) -> Void
    ) -> AnyView

    /// Returns a view that presents a full-screen document browser for opening one document.
    ///
    /// A tap on a document asks `confirmation` first; `onOpen` runs only after the user confirms.
    func documentBrowser(
        type: DocumentType,
        confirmation: DocumentOpenConfirmation,
        isPresented: Binding<Bool>,
        onOpen: @escaping (URL) -> Void
    ) -> AnyView

    /// Returns a view that presents `content` as a popover anchored to the view it is the background of.
    ///
    /// While `canDismiss()` is `false`, a tap outside the popover runs `onDismissAttempt` instead of closing it.
    /// `content` is built in a new presentation, so it gets only the environment it is given explicitly.
    func anchoredPopover(
        isPresented: Binding<Bool>,
        canDismiss: @escaping () -> Bool,
        onDismissAttempt: @escaping () -> Void,
        content: @escaping () -> AnyView
    ) -> AnyView
}

/// What a platform without an implementation of its own shows.
public extension PlatformPresenters {
    /// Logs a fault and closes at once: only Android's screens ask for it.
    func importPicker(
        isPresented: Binding<Bool>,
        onPick: @escaping (Result<URL, Error>) -> Void
    ) -> AnyView {
        AnyView(MissingPresenterView(name: "import picker", isPresented: isPresented))
    }

    /// SwiftUI's own popover, or a sheet on Android, where SkipUI offers popovers only on tab content.
    ///
    /// Neither can take over a tap outside it: `onDismissAttempt` never runs here.
    func anchoredPopover(
        isPresented: Binding<Bool>,
        canDismiss: @escaping () -> Bool,
        onDismissAttempt: @escaping () -> Void,
        content: @escaping () -> AnyView
    ) -> AnyView {
        #if os(Android)
        AnyView(
            Color.clear.sheet(isPresented: isPresented) {
                content()
                    .presentationDetents([.large])
                    .sheetEdgeBackground()
            }
        )
        #else
        AnyView(
            Color.clear.popover(isPresented: isPresented) {
                content()
                    .interactiveDismissDisabled(!canDismiss())
                    .presentationCompactAdaptation(.popover)
            }
        )
        #endif
    }
}

/// The kind of document a picker opens.
public struct DocumentType: Equatable, Sendable {
    // MARK: - Public Variables

    /// The uniform type identifier the app declares for the documents; `nil` when it declares none.
    public let identifier: String?
    public let fileExtension: String

    // MARK: - Constructors

    public init(
        identifier: String?,
        fileExtension: String
    ) {
        self.identifier = identifier
        self.fileExtension = fileExtension
    }
}

/// The texts of the question a document browser asks before it opens the tapped document.
public struct DocumentOpenConfirmation {
    // MARK: - Public Variables

    public let title: String
    public let message: String
    public let cancelTitle: String
    /// The title of the destructive button that opens the document.
    public let confirmTitle: String

    // MARK: - Constructors

    public init(
        title: String,
        message: String,
        cancelTitle: String,
        confirmTitle: String
    ) {
        self.title = title
        self.message = message
        self.cancelTitle = cancelTitle
        self.confirmTitle = confirmTitle
    }
}

public extension EnvironmentValues {
    /// The platform's system presentations; set once at the app's root.
    ///
    /// Without one (previews, a root that forgot it) the file presentations log a fault and close at once, and
    /// the popover is SwiftUI's own (a sheet on Android).
    var platformPresenters: any PlatformPresenters {
        get { self[PlatformPresentersKey.self] }
        set { self[PlatformPresentersKey.self] = newValue }
    }
}

// MARK: - Environment Key

private struct PlatformPresentersKey: EnvironmentKey {
    static var defaultValue: any PlatformPresenters {
        MainActor.assumeIsolated { MissingPlatformPresenters() }
    }
}

// MARK: - Missing Presenters

/// Stands in until the root sets the platform's presenters.
private struct MissingPlatformPresenters: PlatformPresenters {
    func shareSheet(
        fileURL: URL,
        isPresented: Binding<Bool>,
        onComplete: @escaping (Bool) -> Void
    ) -> AnyView {
        AnyView(MissingPresenterView(name: "share sheet", isPresented: isPresented))
    }

    func exportPicker(
        item: Binding<URL?>,
        onExported: @escaping (URL) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> AnyView {
        let isPresented = Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
        return AnyView(MissingPresenterView(name: "export picker", isPresented: isPresented))
    }

    func openPicker(
        type: DocumentType,
        isPresented: Binding<Bool>,
        onPick: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(MissingPresenterView(name: "open picker", isPresented: isPresented))
    }

    func documentBrowser(
        type: DocumentType,
        confirmation: DocumentOpenConfirmation,
        isPresented: Binding<Bool>,
        onOpen: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(MissingPresenterView(name: "document browser", isPresented: isPresented))
    }
}

/// Logs that a presentation was asked for without presenters, and closes it again so the screen stays usable.
struct MissingPresenterView: View {
    // MARK: - Public Variables

    let name: String
    @Binding var isPresented: Bool

    // MARK: - UI Structure

    var body: some View {
        Color.clear
            .onChange(of: isPresented, initial: true) { _, isPresented in
                guard isPresented else { return }
                #if canImport(os)
                Self.logger.fault("No platform presenters for the \(name, privacy: .public): set them at the root")
                #endif
                self.isPresented = false
            }
    }

    // MARK: - Private Variables

    #if canImport(os)
    private static let logger = os.Logger(subsystem: Bundle.main.bundleIdentifier ?? "", category: "PlatformPresenters")
    #endif
}
