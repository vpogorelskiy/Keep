import Analytics
import CoreUI
import CoreUtilities
import DocumentFileStorage
import FactoryKit
import Foundation
import SwiftUI

/// Shows the system picker for one document while `isPresented` is `true`.
struct OpenPickerView: View {
    // MARK: - Public Variables

    @Binding var isPresented: Bool
    let onPick: (URL) -> Void
    /// The picker didn't open or gave no usable address. Without it the error is only tracked.
    var onFailed: ((Error) -> Void)?

    // MARK: - UI Structure

    var body: some View {
        Color.clear
            .onChange(of: isPresented, initial: true) { _, isPresented in
                guard isPresented else { return }
                show()
            }
    }

    // MARK: - Private Variables

    @State private var picker = DocumentPicker()
}

// MARK: - Private Methods

private extension OpenPickerView {
    func show() {
        let failure = picker.open { address in
            Task { @MainActor in
                isPresented = false
                // No address: the user closed the picker.
                guard let address else { return }
                guard let url = URL(string: address) else {
                    CoreUtilities.Logger.shared.error("[OpenPickerView] the picked address isn't a URL")
                    fail(.unusableAddress)
                    return
                }
                onPick(url)
            }
        }
        if let failure {
            CoreUtilities.Logger.shared.error("[OpenPickerView] the picker didn't open: \(failure)")
            isPresented = false
            fail(.notShown)
        }
    }

    func fail(_ error: DocumentPickerError) {
        if let onFailed {
            onFailed(error)
        } else {
            Container.shared.analyticsService().trackError(layer: .presentation, error: error, operation: .open)
        }
    }
}

/// Shows the system picker, then hands over a copy of the picked document, which stays until the next pick.
struct ImportPickerView: View {
    // MARK: - Public Variables

    @Binding var isPresented: Bool
    let onPick: (Result<URL, Error>) -> Void

    // MARK: - UI Structure

    var body: some View {
        OpenPickerView(
            isPresented: $isPresented,
            onPick: { url in Task { await copy(url) } },
            onFailed: { onPick(.failure($0)) }
        )
    }

    // MARK: - Private Variables

    private var access: DocumentAccess { Container.shared.documentAccess() }

    // MARK: - Constants

    private enum Constants {
        static let folder = "import"
        static let fallbackName = "import.csv"
    }
}

// MARK: - Private Methods

private extension ImportPickerView {
    func copy(_ document: URL) async {
        do {
            let contents = try await access.read(document)
            let name = try await access.metadata(of: document).name
            onPick(.success(try TemporaryFiles.replace(
                in: Constants.folder,
                name: name ?? Constants.fallbackName,
                contents: contents
            )))
        } catch {
            CoreUtilities.Logger.shared.error("[ImportPickerView] reading the picked file failed: \(error)")
            onPick(.failure(error))
        }
    }
}

/// Shows the system picker, then asks before the picked document is opened.
struct ConfirmedOpenPickerView: View {
    // MARK: - Public Variables

    let confirmation: DocumentOpenConfirmation
    @Binding var isPresented: Bool
    let onOpen: (URL) -> Void

    // MARK: - UI Structure

    var body: some View {
        OpenPickerView(isPresented: $isPresented) { pickedURL = $0 }
            .alert(confirmation.title, isPresented: isConfirming, presenting: pickedURL) { url in
                Button(confirmation.cancelTitle, role: .cancel) {}
                Button(confirmation.confirmTitle, role: .destructive) { onOpen(url) }
            } message: { _ in
                Text(confirmation.message)
            }
    }

    // MARK: - Private Variables

    @State private var pickedURL: URL?

    private var isConfirming: Binding<Bool> {
        Binding(
            get: { pickedURL != nil },
            set: { if !$0 { pickedURL = nil } }
        )
    }
}

/// Shows the system picker for a new document while `item` isn't `nil`, and moves `item`'s file into it.
struct ExportPickerView: View {
    // MARK: - Public Variables

    @Binding var item: URL?
    let onExported: (URL) -> Void
    let onFailed: (Error) -> Void

    // MARK: - UI Structure

    var body: some View {
        Color.clear
            .onChange(of: item, initial: true) { _, item in
                guard let item else { return }
                show(for: item)
            }
    }

    // MARK: - Private Variables

    @State private var picker = DocumentPicker()
    private var access: DocumentAccess { Container.shared.documentAccess() }
}

// MARK: - Private Methods

private extension ExportPickerView {
    func show(for file: URL) {
        let failure = picker.create(file.lastPathComponent) { address in
            Task { @MainActor in
                // `item` stays set while the document is written, so the screen counts as busy.
                defer { item = nil }
                // No address: the user closed the picker.
                guard let address else { return }
                guard let url = URL(string: address) else {
                    onFailed(DocumentPickerError.unusableAddress)
                    return
                }
                await fill(url, from: file)
            }
        }
        if let failure {
            CoreUtilities.Logger.shared.error("[ExportPickerView] the picker didn't open: \(failure)")
            item = nil
            onFailed(DocumentPickerError.notShown)
        }
    }

    /// Writes `file` into the document the picker made and deletes `file`.
    func fill(
        _ document: URL,
        from file: URL
    ) async {
        do {
            let contents = try Data(contentsOf: file)
            try await access.write(contents, to: document)
        } catch {
            CoreUtilities.Logger.shared.error("[ExportPickerView] writing the new document failed: \(error)")
            await deleteIfEmpty(document)
            onFailed(error)
            return
        }
        do {
            try FileManager.default.removeItem(at: file)
        } catch {
            CoreUtilities.Logger.shared.warning("[ExportPickerView] deleting the temporary file failed: \(error)")
        }
        onExported(document)
    }

    /// Deletes the empty document the picker made. One with contents may be a file the user chose to replace.
    func deleteIfEmpty(_ document: URL) async {
        do {
            guard let size = try await access.metadata(of: document).size else {
                CoreUtilities.Logger.shared.warning("[ExportPickerView] the unfinished document stays: its size is unknown")
                return
            }
            guard size == 0 else {
                CoreUtilities.Logger.shared.info("[ExportPickerView] the unfinished document stays: it has contents")
                return
            }
        } catch {
            CoreUtilities.Logger.shared.warning("[ExportPickerView] can't check the unfinished document: \(error)")
            return
        }
        if let failure = picker.delete(document.absoluteString) {
            CoreUtilities.Logger.shared.warning("[ExportPickerView] the empty document stays: \(failure)")
        }
    }
}

enum DocumentPickerError: Error {
    case notShown
    case unusableAddress
}
