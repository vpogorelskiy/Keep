#if SKIP
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.os.LocaleListCompat

/// Android's language setting of this app, which Android 13 and later also show in the system settings.
///
/// Before Android 13 AppCompat keeps it itself (`AppLocalesMetadataHolderService` in the manifest).
public final class AppLanguageSetting: @unchecked Sendable {
    public init() {}

    /// The chosen language's tag, or nil while the app follows the device.
    public func current() -> String? {
        let locales = AppCompatDelegate.getApplicationLocales()
        return locales.isEmpty() ? nil : locales.get(0)?.toLanguageTag()
    }

    public func select(_ identifier: String?) {
        let locales = identifier == nil
            ? LocaleListCompat.getEmptyLocaleList()
            : LocaleListCompat.forLanguageTags(identifier!)
        AppCompatDelegate.setApplicationLocales(locales)
    }
}
#endif
