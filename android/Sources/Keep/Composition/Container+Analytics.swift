import Analytics
import FactoryKit
import UsageReporting

extension Container {
    /// Usage statistics and crash reports, off until the user agrees (ADR 0093).
    ///
    /// `KeepAppDelegate.onLaunch` applies the stored answer.
    func registerAnalytics() {
        analyticsService.register { AndroidAnalyticsService(sdk: FirebaseReportingSDK()) }
    }
}
