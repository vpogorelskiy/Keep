import CoreUI
import UIKit

/// The diagnostics added to support emails, from `AppInfo` (CoreUI) and the device.
extension AppInfo {
    /// Appended below the message in support emails, so a reply doesn't need to ask for them.
    var diagnostics: String {
        diagnostics(
            system: UIDevice.current.systemName + " " + UIDevice.current.systemVersion,
            model: Self.modelIdentifier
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

// MARK: - Private Methods

private extension AppInfo {
    /// Hardware model such as "iPhone17,3" (the simulator reports the model it simulates).
    static var modelIdentifier: String {
        if let simulated = ProcessInfo.processInfo.environment[DiagnosticsConstants.simulatorModelKey] {
            return simulated
        }
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { Array($0.prefix { $0 != 0 }) }
        return String(bytes: machine, encoding: .utf8) ?? ""
    }
}

/// An extension can't declare a nested `Constants` type for another module's struct.
private enum DiagnosticsConstants {
    static let simulatorModelKey = "SIMULATOR_MODEL_IDENTIFIER"
    static let separator = " · "
    static let bodyPrefix = "\n\n—\n"
}
