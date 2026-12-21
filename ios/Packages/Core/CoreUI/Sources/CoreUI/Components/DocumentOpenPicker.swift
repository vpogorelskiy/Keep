#if canImport(UIKit)
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The system "open a document" picker, starting in `directoryURL` when given (SwiftUI's
/// `fileImporter` can't choose the starting folder). Opens files in place, not as copies.
public struct DocumentOpenPicker: UIViewControllerRepresentable {
    // MARK: - Constructors

    public init(
        contentTypes: [UTType],
        directoryURL: URL?,
        onPick: @escaping (URL) -> Void
    ) {
        self.contentTypes = contentTypes
        self.directoryURL = directoryURL
        self.onPick = onPick
    }

    // MARK: - Public Methods

    public func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    public func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: false)
        picker.directoryURL = directoryURL
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    // MARK: - Private Variables

    private let contentTypes: [UTType]
    private let directoryURL: URL?
    private let onPick: (URL) -> Void
}

// MARK: - Coordinator

public extension DocumentOpenPicker {
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        // MARK: - Constructors

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        // MARK: - Public Methods

        public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }

        // MARK: - Private Variables

        private let onPick: (URL) -> Void
    }
}
#endif
