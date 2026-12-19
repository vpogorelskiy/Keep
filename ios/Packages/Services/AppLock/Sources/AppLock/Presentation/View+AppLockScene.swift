import SwiftUI
import UIKit

public extension View {
    /// Connects App lock to the scene this view lives in: forwards the scene phase to `controller`
    /// and puts `presenter`'s window into the scene. Apply once, on the app's root view.
    func appLockScene(
        controller: AppLockController,
        presenter: AppLockWindowPresenter
    ) -> some View {
        modifier(AppLockSceneModifier(controller: controller, presenter: presenter))
    }
}

private struct AppLockSceneModifier: ViewModifier {
    // MARK: - Constructors

    init(
        controller: AppLockController,
        presenter: AppLockWindowPresenter
    ) {
        _controller = ObservedObject(wrappedValue: controller)
        self.presenter = presenter
    }

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        let isLocked = controller.state == .locked
        content
            // Belt and braces under the lock window: nothing to see or read while locked, even in
            // the moment between launch and the window's first frame.
            .opacity(isLocked ? 0 : 1)
            .accessibilityHidden(isLocked)
            .background(WindowSceneReader { presenter.attach(to: $0) })
            .onChange(of: scenePhase, initial: true) { _, phase in
                controller.sceneDidChange(to: AppLockScenePhase(phase))
                if phase == .active {
                    presenter.sceneDidBecomeActive()
                }
            }
    }

    // MARK: - Private Variables

    @ObservedObject private var controller: AppLockController
    @Environment(\.scenePhase)
    private var scenePhase
    private let presenter: AppLockWindowPresenter
}

/// Reports the window scene as soon as the view is in a window, before the first frame is shown.
private struct WindowSceneReader: UIViewRepresentable {
    // MARK: - Public Variables

    let onScene: (UIWindowScene) -> Void

    // MARK: - Public Methods

    func makeUIView(context: Context) -> SceneReportingView {
        let view = SceneReportingView()
        view.onScene = onScene
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: SceneReportingView, context: Context) {}
}

private final class SceneReportingView: UIView {
    // MARK: - Public Variables

    var onScene: ((UIWindowScene) -> Void)?

    // MARK: - Public Methods

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let scene = window?.windowScene {
            onScene?(scene)
        }
    }
}

private extension AppLockScenePhase {
    init(_ phase: ScenePhase) {
        switch phase {
        case .active: self = .active
        case .background: self = .background
        default: self = .inactive
        }
    }
}
