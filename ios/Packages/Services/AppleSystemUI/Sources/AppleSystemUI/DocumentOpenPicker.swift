import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The system "open a document" picker, which opens one file in place, not as a copy.
struct DocumentOpenPicker: UIViewControllerRepresentable {
    // MARK: - Constructors

    init(
        contentTypes: [UTType],
        onPick: @escaping (URL) -> Void
    ) {
        self.contentTypes = contentTypes
        self.onPick = onPick
    }

    // MARK: - Public Methods

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: false)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    // MARK: - Private Variables

    private let contentTypes: [UTType]
    private let onPick: (URL) -> Void
}

// MARK: - Coordinator

extension DocumentOpenPicker {
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        // MARK: - Constructors

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        // MARK: - Public Methods

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }

        // MARK: - Private Variables

        private let onPick: (URL) -> Void
    }
}
