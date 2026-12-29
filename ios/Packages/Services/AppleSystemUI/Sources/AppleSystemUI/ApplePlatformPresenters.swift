import CoreUI
import SwiftUI
import UniformTypeIdentifiers

/// The iOS presenters: UIKit's share sheet, document pickers, document browser and an anchored popover.
///
/// Integration registers it and sets it as ``SwiftUI/EnvironmentValues/platformPresenters`` at the root (ADR 0082).
public struct ApplePlatformPresenters: PlatformPresenters {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func shareSheet(
        fileURL: URL,
        isPresented: Binding<Bool>,
        onComplete: @escaping (Bool) -> Void
    ) -> AnyView {
        AnyView(
            ActivityShareSheet(fileURL: fileURL, isPresented: isPresented, onComplete: onComplete)
                .frame(width: 0, height: 0)
        )
    }

    public func exportPicker(
        item: Binding<URL?>,
        onExported: @escaping (URL) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> AnyView {
        let isPresented = Binding(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
        return AnyView(
            Color.clear.sheet(isPresented: isPresented) {
                if let fileURL = item.wrappedValue {
                    DocumentExportPicker(fileURL: fileURL, onExported: onExported)
                }
            }
        )
    }

    public func openPicker(
        type: DocumentType,
        isPresented: Binding<Bool>,
        onPick: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(
            Color.clear.sheet(isPresented: isPresented) {
                DocumentOpenPicker(contentTypes: [type.uniformType], onPick: onPick)
                    .ignoresSafeArea()
            }
        )
    }

    public func documentBrowser(
        type: DocumentType,
        confirmation: DocumentOpenConfirmation,
        isPresented: Binding<Bool>,
        onOpen: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(
            Color.clear.sheet(isPresented: isPresented) {
                DocumentBrowser(
                    contentTypes: [type.uniformType],
                    confirmation: confirmation,
                    onOpen: onOpen,
                    isPresented: isPresented
                )
            }
        )
    }

    public func anchoredPopover(
        isPresented: Binding<Bool>,
        canDismiss: @escaping () -> Bool,
        onDismissAttempt: @escaping () -> Void,
        content: @escaping () -> AnyView
    ) -> AnyView {
        AnyView(
            PopoverPresenter(
                isPresented: isPresented,
                canDismiss: canDismiss,
                onDismissAttempt: onDismissAttempt,
                content: content
            )
        )
    }
}

// MARK: - DocumentType

private extension DocumentType {
    var uniformType: UTType {
        .document(identifier: identifier, fileExtension: fileExtension)
    }
}
