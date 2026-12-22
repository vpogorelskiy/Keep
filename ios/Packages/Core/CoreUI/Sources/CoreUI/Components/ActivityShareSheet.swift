#if canImport(UIKit)
import SwiftUI
import UIKit

/// Wraps `UIActivityViewController` so it can be presented from SwiftUI.
///
/// Using `UIActivityViewController` instead of `ShareLink` lets iOS show the
/// iCloud Drive "Collaborate / Send Copy" segmented control, which `ShareLink`
/// suppresses on some OS versions.
public struct ActivityShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    @Binding var isPresented: Bool

    public init(
        activityItems: [Any],
        isPresented: Binding<Bool>
    ) {
        self.activityItems = activityItems
        _isPresented = isPresented
    }

    public func makeCoordinator() -> Coordinator { Coordinator(isPresented: $isPresented) }

    public func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    public func updateUIViewController(_ parent: UIViewController, context: Context) {
        guard isPresented, parent.presentedViewController == nil else { return }

        let vc = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
        vc.completionWithItemsHandler = { _, _, _, _ in
            isPresented = false
        }

        if let popover = vc.popoverPresentationController {
            popover.sourceView = parent.view
            popover.sourceRect = CGRect(
                x: parent.view.bounds.midX,
                y: parent.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }

        parent.present(vc, animated: true)
    }

    /// Holds the presentation binding of the sheet.
    public final class Coordinator {
        @Binding var isPresented: Bool
        init(isPresented: Binding<Bool>) { _isPresented = isPresented }
    }
}
#endif
