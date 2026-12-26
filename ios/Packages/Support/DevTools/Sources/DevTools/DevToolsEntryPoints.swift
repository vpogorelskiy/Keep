import FactoryKit
import Foundation
import SwiftUI

/// What the app shows of the developer tools (Settings › Developer). The recovery tools exist only in builds
/// with `ALLOW_IAP_BYPASS` (Debug and Beta).
@MainActor
public enum DevToolsEntryPoints {
    // MARK: - Public Variables

    /// A file to show the recovery screen's "new file saved" follow-up for; `nil` when the developer
    /// tools haven't saved one.
    public static var newFileSavedPreviewURL: URL? {
        #if ALLOW_IAP_BYPASS
        Container.shared.documentRecoveryDevTools().pendingNewFileSavedURL
        #else
        nil
        #endif
    }

    /// Marks the developer tools' "new file saved" preview as shown.
    public static func clearNewFileSavedPreview() {
        #if ALLOW_IAP_BYPASS
        Container.shared.documentRecoveryDevTools().clearPendingNewFileSavedURL()
        #endif
    }

    // MARK: - Public Methods

    public static func makeAddTransactionsScreen() -> AnyView {
        AnyView(DevAddTransactionsScreen(viewModel: Container.shared.devAddTransactionsViewModel()))
    }

    public static func makeDocumentRecoveryScreen() -> AnyView {
        #if ALLOW_IAP_BYPASS
        AnyView(DevDocumentRecoveryScreen(tools: Container.shared.documentRecoveryDevTools()))
        #else
        AnyView(EmptyView())
        #endif
    }

    /// The Data Store Inspector: file facts, entity counts incl. tombstones, and each
    /// store's content checksum.
    public static func makeDataStoreInspectorScreen() -> AnyView {
        #if ALLOW_IAP_BYPASS
        AnyView(DevDataStoreInspectorScreen(inspector: Container.shared.devDataStoreInspector()))
        #else
        AnyView(EmptyView())
        #endif
    }

    /// Ends a space file problem simulated from the recovery tools.
    public static func stopDocumentFailureSimulation() async {
        #if ALLOW_IAP_BYPASS
        await Container.shared.documentRecoveryDevTools().stopSimulation()
        #endif
    }
}
