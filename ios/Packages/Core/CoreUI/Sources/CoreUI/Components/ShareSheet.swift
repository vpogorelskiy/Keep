#if canImport(UIKit)
import SwiftUI
import UIKit

/// SwiftUI wrapper around `UIActivityViewController`. Present via `.sheet(isPresented:)`
/// and pass one or more items (e.g. a file URL) to share through the system share menu.
public struct ShareSheet: UIViewControllerRepresentable {
    // MARK: - Public Variables

    public let items: [Any]
    /// Called when the sheet closes; `true` if the user actually shared the item.
    public let onComplete: ((Bool) -> Void)?

    // MARK: - Constructors

    public init(
        items: [Any],
        onComplete: ((Bool) -> Void)? = nil
    ) {
        self.items = items
        self.onComplete = onComplete
    }

    // MARK: - Public Methods

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onComplete?(completed)
        }
        return controller
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
