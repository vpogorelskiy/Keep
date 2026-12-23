import SwiftUI
import UIKit

/// The system "save to a location" picker, which moves a prepared file to where the user chooses.
struct DocumentExportPicker: UIViewControllerRepresentable {
    // MARK: - Constructors

    init(
        fileURL: URL,
        onExported: @escaping (URL) -> Void
    ) {
        self.fileURL = fileURL
        self.onExported = onExported
    }

    // MARK: - Public Methods

    func makeCoordinator() -> Coordinator { Coordinator(onExported: onExported) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [fileURL], asCopy: false)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    // MARK: - Private Variables

    private let fileURL: URL
    private let onExported: (URL) -> Void
}

// MARK: - Coordinator

extension DocumentExportPicker {
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        // MARK: - Constructors

        init(onExported: @escaping (URL) -> Void) {
            self.onExported = onExported
        }

        // MARK: - Public Methods

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onExported(url)
        }

        // MARK: - Private Variables

        private let onExported: (URL) -> Void
    }
}
