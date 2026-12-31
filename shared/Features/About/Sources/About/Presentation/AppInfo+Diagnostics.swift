import CoreUI

/// The diagnostics added to support emails, from `AppInfo` (CoreUI) and the device.
extension AppInfo {
    /// Appended below the message in support emails, so a reply doesn't need to ask for them.
    @MainActor var diagnostics: String {
        diagnostics(
            system: DeviceInfo.system,
            model: DeviceInfo.model
        )
    }

    /// The support-email diagnostics for a given OS (e.g. "iOS 26.1") and device model
    /// (e.g. "iPhone17,3"): app line, then device line, below a separator.
    func diagnostics(
        system: String,
        model: String
    ) -> String {
        let build = [name, version].joined(separator: DiagnosticsConstants.separator)
        let device = [system, model].joined(separator: DiagnosticsConstants.separator)
        return DiagnosticsConstants.bodyPrefix + build + "\n" + device
    }
}

/// An extension can't declare a nested `Constants` type for another module's struct.
private enum DiagnosticsConstants {
    static let separator = " · "
    static let bodyPrefix = "\n\n—\n"
}
