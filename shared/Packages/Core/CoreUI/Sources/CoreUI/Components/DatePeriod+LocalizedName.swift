import Assets
import CoreDomain

public extension DatePeriod {
    /// The period type's name for menus, in the app's language.
    var localizedName: String {
        switch self {
        case .day: Strings.Common.periodDay
        case .week: Strings.Common.periodWeek
        case .month: Strings.Common.periodMonth
        case .year: Strings.Common.periodYear
        case .custom: Strings.Common.periodCustom
        case .allTime: Strings.Common.periodAllTime
        }
    }
}
