import CoreUI
import HelpApi

/// What a UI-test launch asks of the tips. `Container+Help` builds it from `UITestLaunchConfigurator`;
/// outside UI tests, nothing.
struct FeatureTipsLaunchOptions: Equatable {
    /// Which tips a UI-test launch shows regardless of their rules.
    enum Testing: Equatable {
        /// The default in UI tests: no tip covers what a test taps.
        case hideAll
        case showAll
        /// The listed tips, or none: the tips follow their rules.
        case show([FeatureTipID])
    }

    // MARK: - Public Variables

    /// `--reset-storage`: start from a datastore where no tip has shown or been dismissed.
    let resetsDatastore: Bool
    /// `nil` outside UI tests: the tips follow their rules.
    let testing: Testing?

    // MARK: - Constructors

    /// - Parameter showTipsValue: the value after `--ui-show-tips`: `AppLaunchArguments.showTipsAll`,
    ///   `AppLaunchArguments.showTipsNone` or comma-separated `FeatureTipID` raw values.
    init(
        isUITesting: Bool,
        resetsStorage: Bool,
        showTipsValue: String?
    ) {
        guard isUITesting else {
            resetsDatastore = false
            testing = nil
            return
        }
        resetsDatastore = resetsStorage
        testing = Self.testing(showTipsValue: showTipsValue)
    }
}

// MARK: - Private Methods

private extension FeatureTipsLaunchOptions {
    static func testing(showTipsValue: String?) -> Testing {
        guard let value = showTipsValue else {
            return .hideAll
        }
        if value == AppLaunchArguments.showTipsAll {
            return .showAll
        }
        if value == AppLaunchArguments.showTipsNone {
            return .show([])
        }
        let ids = value.split(separator: ",").map { rawID in
            guard let id = FeatureTipID(rawValue: String(rawID)) else {
                preconditionFailure("Unknown \(AppLaunchArguments.showTips) value: \(rawID)")
            }
            return id
        }
        return .show(ids)
    }
}
