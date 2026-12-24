import AppLock
import CoreUI
import FactoryKit
import Help
import HelpApi
import SwiftUI

/// The app's root view: AppUI's root with what only the composition root can add.
///
/// It sets the platform's ``PlatformPresenters`` and feature tips for every screen and connects App lock to the
/// window scene, above everything the root presents (ADR 0035, ADR 0062, ADR 0082).
public struct KeepRootView: View {
    // MARK: - Constructors

    public init() {}

    // MARK: - UI Structure

    public var body: some View {
        Container.shared
            .appRootViewFactory()
            .makeAppRootView()
            .environment(\.platformPresenters, Container.shared.platformPresenters())
            .environment(\.featureTipAnchoring, Container.shared.featureTipAnchoring())
            .appLockScene(
                controller: Container.shared.appLockController(),
                presenter: Container.shared.appLockWindowPresenter()
            )
    }
}
