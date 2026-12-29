#if SKIP
import java.time.temporal.WeekFields

/// Starts the weeks of Material's date pickers on a chosen day.
enum MaterialWeek {
    /// `deviceLocale` with weeks starting on `firstWeekday` (1 is Sunday, as in `Calendar`).
    ///
    /// Material takes the first weekday from the locale only. The day is set as a Unicode extension, or taken from a
    /// region that starts its week then on systems that ignore the extension.
    static func locale(
        _ deviceLocale: java.util.Locale,
        firstWeekday: Int
    ) -> java.util.Locale {
        let keywords = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        let regions = ["US", "GB", "GB", "GB", "GB", "MV", "EG"]
        let index = firstWeekday - 1
        let tagged = java.util.Locale.Builder().setLocale(deviceLocale).setUnicodeLocaleKeyword("fw", keywords[index]).build()
        // java.time counts Monday as 1 and Sunday as 7.
        let isoWeekday = index == 0 ? 7 : index
        if WeekFields.of(tagged).firstDayOfWeek.value == isoWeekday {
            return tagged
        }
        return java.util.Locale.Builder().setLocale(deviceLocale).setRegion(regions[index]).build()
    }
}
#endif
