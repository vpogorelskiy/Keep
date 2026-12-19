import SwiftUI

/// Factory for building Export feature views. Used by routers to obtain view instances
/// while keeping action handling in the router.
@MainActor
public protocol ExportViewsFactory {
    /// Builds the CSV import flow's first screen.
    func buildImportTransactionsScreen() -> AnyView

    /// Builds the CSV export screen.
    func buildExportTransactionsScreen() -> AnyView
}
