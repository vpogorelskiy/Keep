import SwiftUI

/// Builds the Shared access screens. AppUI decides where they appear.
@MainActor
public protocol SharedAccessViewsFactory {
    /// Settings › Shared access: set up, status, invite, stop or leave.
    func buildSharedAccessView() -> AnyView

    /// The sheet for the `.keep` file `IncomingFileHandling` is working on. Present it while
    /// `IncomingFileHandling.isActive` is true.
    func buildIncomingFileSheet() -> AnyView

    /// The screen that blocks the app until it has a valid space file. Lay it over everything while
    /// `DocumentRecoveryHandling.isShowing` is true.
    func buildDocumentRecoveryScreen() -> AnyView

    /// The "Opening your data…" overlay with Cancel. Lay it over everything, always: it draws nothing unless a
    /// file the user chose takes long to open.
    func buildDocumentOpeningOverlay() -> AnyView
}
