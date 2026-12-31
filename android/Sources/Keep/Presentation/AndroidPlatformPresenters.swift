import CoreUI
import SwiftUI

/// The Android presenters: the system's document pickers and share sheet (ADR 0082, 0086).
///
/// `KeepRootView` sets it as `platformPresenters`. The popover is CoreUI's default for Android.
struct AndroidPlatformPresenters: PlatformPresenters {
    func shareSheet(
        fileURL: URL,
        isPresented: Binding<Bool>,
        onComplete: @escaping (Bool) -> Void
    ) -> AnyView {
        AnyView(ShareSheetView(fileURL: fileURL, isPresented: isPresented, onComplete: onComplete))
    }

    func importPicker(
        isPresented: Binding<Bool>,
        onPick: @escaping (Result<URL, Error>) -> Void
    ) -> AnyView {
        AnyView(ImportPickerView(isPresented: isPresented, onPick: onPick))
    }

    func exportPicker(
        item: Binding<URL?>,
        onExported: @escaping (URL) -> Void,
        onFailed: @escaping (Error) -> Void
    ) -> AnyView {
        AnyView(ExportPickerView(item: item, onExported: onExported, onFailed: onFailed))
    }

    func openPicker(
        type: DocumentType,
        isPresented: Binding<Bool>,
        onPick: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(OpenPickerView(isPresented: isPresented, onPick: onPick))
    }

    func documentBrowser(
        type: DocumentType,
        confirmation: DocumentOpenConfirmation,
        isPresented: Binding<Bool>,
        onOpen: @escaping (URL) -> Void
    ) -> AnyView {
        AnyView(ConfirmedOpenPickerView(confirmation: confirmation, isPresented: isPresented, onOpen: onOpen))
    }
}
