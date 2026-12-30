import CoreUtilities
import Foundation

extension Bundle {
    /// The Info.plist value a build setting fills in, or `nil` when the key is missing, empty or unexpanded.
    ///
    /// The build settings are in `Config/*.xcconfig` (ADR 0060). A `nil` is a build mistake or the bundle
    /// of a package test, and logs a line.
    func buildSettingValue(forKey key: String) -> String? {
        guard let value = object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty, !value.contains("$(") else {
            Logger.shared.error("No \(key) in Info.plist")
            return nil
        }
        return value
    }
}
