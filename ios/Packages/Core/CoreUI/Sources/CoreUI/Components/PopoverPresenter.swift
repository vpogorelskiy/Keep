#if canImport(UIKit)
import SwiftUI
import UIKit

/// Presents `content` as a UIKit popover anchored to the view it's attached to (as a `.background`),
/// on iPhone too. Unlike SwiftUI's `.popover`, a tap outside can be taken over: while `canDismiss()` is
/// `false`, a clear view under the popover catches taps outside it and runs `onDismissAttempt` (the
/// Custom period popover closes an open calendar), and the popover stays. Otherwise a tap outside
/// closes the popover as usual.
///
/// The catcher is needed because a popover that refuses to close lets the tap through to the screen
/// underneath, and UIKit's `presentationControllerShouldDismiss` is also asked for taps inside an
/// inline calendar and for accessibility queries, so it can't tell a tap outside apart.
///
/// Content gets a new hosting controller, so pass any environment it needs explicitly.
struct PopoverPresenter<Content: View>: UIViewControllerRepresentable {
    // MARK: - Public Variables

    @Binding var isPresented: Bool
    let canDismiss: () -> Bool
    let onDismissAttempt: () -> Void
    let content: () -> Content

    // MARK: - Public Methods

    func makeUIViewController(context: Context) -> UIViewController {
        let anchor = UIViewController()
        anchor.view.backgroundColor = .clear
        anchor.view.isUserInteractionEnabled = false
        return anchor
    }

    func updateUIViewController(_ anchor: UIViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if isPresented {
            if let host = coordinator.host {
                host.rootView = content()
                coordinator.updateCatcher()
            } else {
                present(from: anchor, coordinator: coordinator)
            }
        } else if let host = coordinator.host {
            coordinator.host = nil
            coordinator.removeCatcher()
            host.dismiss(animated: true)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }
}

// MARK: - Coordinator

extension PopoverPresenter {
    final class Coordinator: NSObject, UIPopoverPresentationControllerDelegate {
        // MARK: - Public Variables

        var parent: PopoverPresenter
        var host: UIHostingController<Content>?

        // MARK: - Constructors

        init(parent: PopoverPresenter) {
            self.parent = parent
        }

        // MARK: - Public Methods

        /// A popover on iPhone too, not a sheet.
        func adaptivePresentationStyle(
            for controller: UIPresentationController,
            traitCollection: UITraitCollection
        ) -> UIModalPresentationStyle {
            .none
        }

        /// UIKit asks this often (accessibility queries too), not only on a tap: answer without side effects.
        func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
            parent.canDismiss()
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            host = nil
            removeCatcher()
            parent.isPresented = false
        }

        /// Shows the catcher under the popover while `canDismiss()` is `false`, hides it otherwise.
        func updateCatcher() {
            guard let host, let container = host.presentationController?.containerView else { return }
            let catcher = catcher ?? makeCatcher()
            if catcher.superview !== container,
               let popoverView = container.subviews.first(where: { host.view.isDescendant(of: $0) }) {
                catcher.frame = container.bounds
                container.insertSubview(catcher, belowSubview: popoverView)
            }
            catcher.isHidden = parent.canDismiss()
        }

        func removeCatcher() {
            catcher?.removeFromSuperview()
            catcher = nil
        }

        // MARK: - Private Variables

        /// Clear, full-screen, right under the popover: takes taps outside it.
        private var catcher: UIView?
    }
}

// MARK: - Private Methods

private extension PopoverPresenter {
    func present(from anchor: UIViewController, coordinator: Coordinator) {
        let host = UIHostingController(rootView: content())
        host.sizingOptions = .preferredContentSize
        host.view.backgroundColor = .clear
        host.modalPresentationStyle = .popover
        if let popover = host.popoverPresentationController {
            popover.sourceView = anchor.view
            popover.sourceRect = anchor.view.bounds
            popover.permittedArrowDirections = [.up, .down]
            popover.delegate = coordinator
        }
        coordinator.host = host
        // After the period menu has closed: presenting during its dismissal would be refused.
        DispatchQueue.main.async { [weak anchor] in
            // Closed or replaced before it could show, or the switcher went away: nothing to present.
            guard let anchor, coordinator.host === host, host.presentingViewController == nil else { return }
            anchor.present(host, animated: true) {
                coordinator.updateCatcher()
            }
        }
    }
}

private extension PopoverPresenter.Coordinator {
    func makeCatcher() -> UIView {
        let view = OutsideTapCatcher { [weak self] in
            self?.parent.onDismissAttempt()
        }
        catcher = view
        return view
    }
}

// MARK: - Outside Tap Catcher

/// A clear view that reports taps; not generic, so it can be an Objective-C target.
private final class OutsideTapCatcher: UIView {
    // MARK: - Constructors

    init(onTap: @escaping () -> Void) {
        self.onTap = onTap
        super.init(frame: .zero)
        backgroundColor = .clear
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isAccessibilityElement = false
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Private Variables

    private let onTap: () -> Void
}

// MARK: - Private Methods

private extension OutsideTapCatcher {
    @objc
    func tapped() {
        onTap()
    }
}
#endif
