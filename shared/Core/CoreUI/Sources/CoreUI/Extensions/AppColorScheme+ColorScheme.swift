import CoreUtilities
import SwiftUI

public extension AppColorScheme {
    /// Returns the SwiftUI ColorScheme for this preference.
    ///
    /// `.system` returns `nil` so that `.preferredColorScheme(nil)` follows the device setting.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
