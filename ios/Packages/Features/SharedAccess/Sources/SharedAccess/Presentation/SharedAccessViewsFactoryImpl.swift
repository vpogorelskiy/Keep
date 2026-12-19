import Combine
import SharedAccessApi
import SwiftUI

/// Builds the Shared access screens. The view model's services come from Integration, which also owns the
/// one `IncomingFileCoordinator` the incoming-file sheet shows.
public final class SharedAccessViewsFactoryImpl: SharedAccessViewsFactory {
    public typealias Deps = SharedAccessViewModelDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        incomingFiles: IncomingFileCoordinator
    ) {
        self.deps = deps
        self.incomingFiles = incomingFiles
    }

    // MARK: - Public Methods

    public func buildSharedAccessView() -> AnyView {
        AnyView(SharedAccessScreen(viewModel: SharedAccessViewModel(deps: deps)))
    }

    public func buildIncomingFileSheet() -> AnyView {
        AnyView(IncomingFileSheet(coordinator: incomingFiles))
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let incomingFiles: IncomingFileCoordinator
}
