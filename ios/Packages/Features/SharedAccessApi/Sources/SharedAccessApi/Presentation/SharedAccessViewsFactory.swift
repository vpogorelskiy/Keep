import SwiftUI

/// Builds the Shared access screens. AppUI decides where they appear.
@MainActor
public protocol SharedAccessViewsFactory {
    /// Settings › Shared access: set up, status, invite, stop or leave.
    func buildSharedAccessView() -> AnyView

    /// The sheet for the `.keep` file `IncomingFileHandling` is working on. Present it while
    /// `IncomingFileHandling.isActive` is true.
    func buildIncomingFileSheet() -> AnyView
}
