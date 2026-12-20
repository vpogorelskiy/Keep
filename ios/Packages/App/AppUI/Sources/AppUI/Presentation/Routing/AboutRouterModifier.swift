import AboutApi
import CoreUI
import FactoryKit
import SwiftUI

/// Resolves `AboutActions` pushes inside the Settings sheet: the Open-source libraries list and a
/// library's license text.
struct AboutRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(path: Binding<NavigationPath>) {
        _path = path
    }

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: AboutActions.self) { action in
                switch action {
                case .openSourceLibraries:
                    deps.aboutViewsFactory.buildOpenSourceLibrariesView()
                        .navigationActionHandler($path)
                case .license(let library):
                    deps.aboutViewsFactory.buildLicenseTextView(library: library)
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

extension View {
    func aboutRouter(path: Binding<NavigationPath>) -> some View {
        modifier(AboutRouterModifier(path: path))
    }
}
