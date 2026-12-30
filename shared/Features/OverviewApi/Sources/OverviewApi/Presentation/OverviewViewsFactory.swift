import CoreDomain
import CoreUI
import SwiftUI

/// Factory for building Overview feature views. Used by routers to obtain view instances.
public protocol OverviewViewsFactory {
    /// Builds the overview screen, optionally scoped to a parent category.
    /// - Parameters:
    ///   - parentCategoryId: When set, shows child categories of this parent. When nil, shows root categories.
    ///   - title: Navigation title (e.g. category name when drilled down)
    ///   - initialSelectedPeriod: When set, the DateSwitcher starts with this period (e.g. when navigating from parent Overview)
    func buildOverviewView(parentCategoryId: String?, title: String?, initialSelectedPeriod: SelectedPeriod?) -> AnyView
}
