import CoreUtilities
import Foundation
#if canImport(SkipFuse)
import SkipFuse
#endif

/// The locale of the device.
///
/// Foundation on Android has no source for it: `Locale.current` is always `en_001`.
enum DeviceLocale {
    /// The device's first system locale, not changed by the app's own language. `nil` if Java can't be asked.
    static var current: Locale? {
        #if os(Android)
        do {
            let resources = try AnyDynamicObject(forStaticsOfClassName: "android.content.res.Resources")
            let system: AnyDynamicObject = try resources.getSystem()!
            let configuration: AnyDynamicObject = try system.getConfiguration()!
            let locales: AnyDynamicObject = try configuration.getLocales()!
            let first: AnyDynamicObject = try locales.get(0)!
            let tag: String = try first.toLanguageTag()!
            return Locale(identifier: tag)
        } catch {
            CoreUtilities.Logger.shared.error("[DeviceLocale] Reading the system locale failed: \(error)")
            return nil
        }
        #else
        return .current
        #endif
    }
}
