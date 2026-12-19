import ExportApi
import SwiftUI

public protocol ExportViewsFactoryImplDeps: ImportFlowViewModelDeps, ExportTransactionsViewModelDeps {}

public final class ExportViewsFactoryImpl: ExportViewsFactory {
    // MARK: - Constructors

    public init(deps: ExportViewsFactoryImplDeps) {
        self.deps = deps
    }

    // MARK: - ExportViewsFactory

    public func buildImportTransactionsScreen() -> AnyView {
        AnyView(ImportTransactionsScreen(viewModel: ImportFlowViewModel(deps: deps)))
    }

    public func buildExportTransactionsScreen() -> AnyView {
        AnyView(ExportTransactionsScreen(viewModel: ExportTransactionsViewModel(deps: deps)))
    }

    // MARK: - Private Variables

    private let deps: ExportViewsFactoryImplDeps
}
