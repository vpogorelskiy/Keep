#if canImport(SwiftUI)
import SwiftUI
#endif

/// Represents the app-wide theme preference selected by the user.
public enum AppColorScheme: String, CaseIterable, Identifiable {
    case system, light, dark

    public var id: String { rawValue }

    #if canImport(SwiftUI)
    /// Returns the SwiftUI ColorScheme for this preference.
    ///
    /// `.system` returns `nil` so that `.preferredColorScheme(nil)` follows the device setting.
    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
    #endif
}
