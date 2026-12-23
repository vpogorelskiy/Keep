import SwiftUI
import UIKit

/// Presents `UIActivityViewController` for one file from SwiftUI, from a zero-size view in the background.
///
/// It presents the controller itself instead of sitting in a SwiftUI sheet or using `ShareLink`. That way iOS shows
/// the sheet at its native size, and the iCloud Drive "Collaborate / Send Copy" control that `ShareLink` suppresses on
/// some OS versions.
struct ActivityShareSheet: UIViewControllerRepresentable {
    // MARK: - Public Variables

    let fileURL: URL
    @Binding var isPresented: Bool
    let onComplete: (Bool) -> Void

    // MARK: - Public Methods

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ parent: UIViewController, context: Context) {
        guard isPresented, parent.presentedViewController == nil else { return }

        let controller = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onComplete(completed)
            isPresented = false
        }

        if let popover = controller.popoverPresentationController {
            popover.sourceView = parent.view
            popover.sourceRect = CGRect(
                x: parent.view.bounds.midX,
                y: parent.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }

        parent.present(controller, animated: true)
    }
}
