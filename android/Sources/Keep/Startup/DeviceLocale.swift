import CoreUtilities
import Foundation
#if canImport(SkipFuse)
import SkipFuse
#endif

/// The locales Java knows.
///
/// Foundation on Android has no source for them: `Locale.current` is always `en_001`.
enum DeviceLocale {
    /// The device's first system locale, not changed by the app's own language. `nil` if Java can't be asked.
    static var current: Locale? {
        #if os(Android)
        deviceLanguageTag.map(Locale.init(identifier:))
        #else
        .current
        #endif
    }

    /// Hands the app's language and the device's region to `Locale.app` and `Calendar.app`, so dates and numbers
    /// follow them. Call it at launch and on every resume: the user can change either while the app runs.
    static func applyToFormatting() {
        #if os(Android)
        guard let device = deviceLanguageTag, let app = appLanguageTag else { return }
        AppLocale.use(AppLocale.Settings(appLanguageTag: app, deviceLanguageTag: device))
        CoreUtilities.Logger.shared.info("[DeviceLocale] App language \(app), device \(device)")
        #endif
    }
}

#if os(Android)
private extension DeviceLocale {
    static var deviceLanguageTag: String? {
        do {
            let first: AnyDynamicObject = try systemLocales().get(0)!
            let tag: String = try first.toLanguageTag()!
            return tag
        } catch {
            CoreUtilities.Logger.shared.error("[DeviceLocale] Reading the system locale failed: \(error)")
            return nil
        }
    }

    /// The device's `LocaleList`.
    ///
    /// From Android 13 the system's locale service has it: a per-app language also changes the locales of
    /// `Resources.getSystem()` in the app's process. Older versions have neither the service nor that setting.
    static func systemLocales() throws -> AnyDynamicObject {
        let context = ProcessInfo.processInfo.dynamicAndroidContext()
        let manager: AnyDynamicObject? = try context.getSystemService("locale")
        if let manager {
            return try manager.getSystemLocales()!
        }
        let resources = try AnyDynamicObject(forStaticsOfClassName: "android.content.res.Resources")
        let system: AnyDynamicObject = try resources.getSystem()!
        let configuration: AnyDynamicObject = try system.getConfiguration()!
        return try configuration.getLocales()!
    }

    /// The process's default locale, which follows the per-app language setting.
    static var appLanguageTag: String? {
        do {
            let locales = try AnyDynamicObject(forStaticsOfClassName: "java.util.Locale")
            let first: AnyDynamicObject = try locales.getDefault()!
            let tag: String = try first.toLanguageTag()!
            return tag
        } catch {
            CoreUtilities.Logger.shared.error("[DeviceLocale] Reading the app locale failed: \(error)")
            return nil
        }
    }
}
#endif
