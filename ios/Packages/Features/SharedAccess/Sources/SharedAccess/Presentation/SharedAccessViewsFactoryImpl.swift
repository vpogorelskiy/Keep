import SharedAccessApi
import SwiftUI

/// Builds the Shared access screens. The view model's services come from Integration, which also owns the
/// one `IncomingFileCoordinator` the incoming-file sheet shows and the one `DocumentRecoveryViewModel`.
public final class SharedAccessViewsFactoryImpl: SharedAccessViewsFactory {
    public typealias Deps = SharedAccessViewModelDeps

    // MARK: - Constructors

    public init(
        deps: Deps,
        incomingFiles: IncomingFileCoordinator,
        recovery: DocumentRecoveryViewModel
    ) {
        self.deps = deps
        self.incomingFiles = incomingFiles
        self.recovery = recovery
    }

    // MARK: - Public Methods

    public func buildSharedAccessView() -> AnyView {
        AnyView(SharedAccessScreen(viewModel: SharedAccessViewModel(deps: deps)))
    }

    public func buildIncomingFileSheet() -> AnyView {
        AnyView(IncomingFileSheet(coordinator: incomingFiles))
    }

    public func buildDocumentRecoveryScreen() -> AnyView {
        AnyView(DocumentRecoveryScreen(viewModel: recovery))
    }

    public func buildDocumentOpeningOverlay() -> AnyView {
        AnyView(DocumentOpeningOverlay(documentOpenCoordinator: recovery.documentOpenCoordinator))
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let incomingFiles: IncomingFileCoordinator
    private let recovery: DocumentRecoveryViewModel
}
