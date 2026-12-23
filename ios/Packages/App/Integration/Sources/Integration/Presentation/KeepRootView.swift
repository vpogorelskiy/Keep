import AppLock
import CoreUI
import FactoryKit
import SwiftUI

/// The app's root view: AppUI's root with what only the composition root can add.
///
/// It sets the platform's ``PlatformPresenters`` for every screen and connects App lock to the window scene, above
/// everything the root presents (ADR 0035, ADR 0082).
public struct KeepRootView: View {
    // MARK: - Constructors

    public init() {}

    // MARK: - UI Structure

    public var body: some View {
        Container.shared
            .appRootViewFactory()
            .makeAppRootView()
            .environment(\.platformPresenters, Container.shared.platformPresenters())
            .appLockScene(
                controller: Container.shared.appLockController(),
                presenter: Container.shared.appLockWindowPresenter()
            )
    }
}
