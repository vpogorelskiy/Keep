import CoreUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Wraps `UIDocumentBrowserViewController` for opening one existing document from SwiftUI.
///
/// A tap on a document asks `confirmation` on top of the browser. The browser closes only when the user confirms,
/// so a cancelled question leaves it open for another choice.
struct DocumentBrowser: UIViewControllerRepresentable {
    // MARK: - Public Variables

    let contentTypes: [UTType]
    let confirmation: DocumentOpenConfirmation
    let onOpen: (URL) -> Void
    @Binding var isPresented: Bool

    // MARK: - Public Methods

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ parent: UIViewController, context: Context) {
        context.coordinator.parent = self
        guard isPresented, parent.children.isEmpty else { return }

        let browser = UIDocumentBrowserViewController(forOpening: contentTypes)
        browser.delegate = context.coordinator
        browser.allowsDocumentCreation = false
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
}

// MARK: - Coordinator

extension DocumentBrowser {
    final class Coordinator: NSObject, UIDocumentBrowserViewControllerDelegate {
        // MARK: - Public Variables

        var parent: DocumentBrowser

        // MARK: - Constructors

        init(_ parent: DocumentBrowser) {
            self.parent = parent
        }

        // MARK: - Public Methods

        func documentBrowser(
            _ controller: UIDocumentBrowserViewController,
            didPickDocumentsAt documentURLs: [URL]
        ) {
            guard let url = documentURLs.first else { return }
            presentConfirmation(on: controller) { [weak self] in
                self?.parent.onOpen(url)
                self?.dismiss(controller)
            }
        }
    }
}

// MARK: - Private Methods

private extension DocumentBrowser.Coordinator {
    func presentConfirmation(
        on presenter: UIViewController,
        completion: @escaping () -> Void
    ) {
        let confirmation = parent.confirmation
        let alert = UIAlertController(
            title: confirmation.title,
            message: confirmation.message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: confirmation.cancelTitle, style: .cancel))
        alert.addAction(UIAlertAction(title: confirmation.confirmTitle, style: .destructive) { _ in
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
