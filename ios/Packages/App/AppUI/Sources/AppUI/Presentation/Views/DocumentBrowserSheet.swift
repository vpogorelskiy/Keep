import Assets
import StorageApi
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Wraps `UIDocumentBrowserViewController` for use from SwiftUI.
///
/// Presents a full-screen document browser where the user can:
/// - Tap an existing file to open it (`onOpen`)
/// - Tap "+" to create a new file at a chosen location (`onCreated`)
struct DocumentBrowserSheet: UIViewControllerRepresentable {
    let contentTypes: [UTType]
    let allowsDocumentCreation: Bool
    /// Called before the browser places a new file. Must write current document data to a
    /// temp file with the given name and return its URL.
    let templateProvider: ((String) throws -> URL)?
    /// Called when the user taps an existing document.
    let onOpen: (URL) -> Void
    /// Called with the security-scoped destination URL after the browser has placed the new file.
    let onCreated: ((URL) -> Void)?
    @Binding var isPresented: Bool

    init(
        contentTypes: [UTType],
        allowsDocumentCreation: Bool = true,
        templateProvider: ((String) throws -> URL)? = nil,
        onOpen: @escaping (URL) -> Void,
        onCreated: ((URL) -> Void)? = nil,
        isPresented: Binding<Bool>
    ) {
        self.contentTypes = contentTypes
        self.allowsDocumentCreation = allowsDocumentCreation
        self.templateProvider = templateProvider
        self.onOpen = onOpen
        self.onCreated = onCreated
        _isPresented = isPresented
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ parent: UIViewController, context: Context) {
        guard isPresented, parent.children.isEmpty else { return }

        let browser = UIDocumentBrowserViewController(forOpening: contentTypes)
        browser.delegate = context.coordinator
        browser.allowsDocumentCreation = allowsDocumentCreation
        browser.allowsPickingMultipleItems = false
        let coordinator = context.coordinator
        browser.additionalLeadingNavigationBarButtonItems = [
            UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak coordinator] _ in
                coordinator?.parent.isPresented = false
            })
        ]

        parent.addChild(browser)
        browser.view.translatesAutoresizingMaskIntoConstraints = false
        parent.view.addSubview(browser.view)
        NSLayoutConstraint.activate([
            browser.view.topAnchor.constraint(equalTo: parent.view.topAnchor),
            browser.view.bottomAnchor.constraint(equalTo: parent.view.bottomAnchor),
            browser.view.leadingAnchor.constraint(equalTo: parent.view.leadingAnchor),
            browser.view.trailingAnchor.constraint(equalTo: parent.view.trailingAnchor)
        ])
        browser.didMove(toParent: parent)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UIDocumentBrowserViewControllerDelegate {
        var parent: DocumentBrowserSheet

        init(_ parent: DocumentBrowserSheet) {
            self.parent = parent
        }

        // MARK: - UIDocumentBrowserViewControllerDelegate

        func documentBrowser(
            _ controller: UIDocumentBrowserViewController,
            didPickDocumentsAt documentURLs: [URL]
        ) {
            guard let url = documentURLs.first else { return }
            presentOverwriteAlert(on: controller) { [weak self] in
                self?.parent.onOpen(url)
                self?.dismiss(controller)
            }
        }

        func documentBrowser(
            _ controller: UIDocumentBrowserViewController,
            didRequestDocumentCreationWithHandler importHandler: @escaping (URL?, UIDocumentBrowserViewController.ImportMode) -> Void
        ) {
            presentFilenameAlert(on: controller) { [weak self] fileName in
                guard let self, let fileName, let templateProvider = self.parent.templateProvider else {
                    importHandler(nil, .none)
                    return
                }
                do {
                    let templateURL = try templateProvider(fileName)
                    importHandler(templateURL, .copy)
                } catch {
                    importHandler(nil, .none)
                }
            }
        }

        func documentBrowser(
            _ controller: UIDocumentBrowserViewController,
            didImportDocumentAt sourceURL: URL,
            toDestinationURL destinationURL: URL
        ) {
            parent.onCreated?(destinationURL)
            dismiss(controller)
        }

        func documentBrowser(
            _ controller: UIDocumentBrowserViewController,
            failedToImportDocumentAt documentURL: URL,
            error: (any Error)?
        ) {
            dismiss(controller)
        }
    }
}

// MARK: - Private Methods

private extension DocumentBrowserSheet.Coordinator {
    func presentFilenameAlert(
        on presenter: UIViewController,
        completion: @escaping (String?) -> Void
    ) {
        let alert = UIAlertController(
            title: Strings.AppUI.newFileName,
            message: Strings.AppUI.newFileNamePrompt,
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.autocorrectionType = .no
            textField.autocapitalizationType = .none
        }
        alert.addAction(UIAlertAction(title: Strings.Common.cancel, style: .cancel) { _ in
            completion(nil)
        })
        alert.addAction(UIAlertAction(title: Strings.Common.save, style: .default) { [weak alert] _ in
            completion(alert?.textFields?.first?.text)
        })
        presenter.present(alert, animated: true)
    }

    func presentOverwriteAlert(
        on presenter: UIViewController,
        completion: @escaping () -> Void
    ) {
        let alert = UIAlertController(
            title: Strings.AppUI.openFileWarningTitle,
            message: Strings.AppUI.openFileWarningMessage,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: Strings.Common.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: Strings.Common.confirm, style: .destructive) { _ in
            completion()
        })
        presenter.present(alert, animated: true)
    }

    func dismiss(_ controller: UIDocumentBrowserViewController) {
        controller.willMove(toParent: nil)
        controller.view.removeFromSuperview()
        controller.removeFromParent()
        parent.isPresented = false
    }
}
