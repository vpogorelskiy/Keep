import HelpApi
import TipKit

/// The TipKit calls `FeatureTipsController` makes. A protocol so its tests can check them without TipKit's
/// app-wide datastore. It passes calls through; which tip type an id means is `FeatureTipID.tip` (HelpApi).
protocol TipKitClient {
    func resetDatastore() throws
    func hideAllTipsForTesting()
    func showAllTipsForTesting()
    func showTipsForTesting(_ ids: [FeatureTipID])
    func configure() throws
    func donate(_ event: Tips.Event<Tips.EmptyDonation>)
    /// Invalidates the tip, or its preview when `previewID` is set (`FeatureTipPreviews`).
    func invalidate(
        _ id: FeatureTipID,
        previewID: String?
    )
}

/// `TipKitClient` on the real TipKit.
struct SystemTipKitClient: TipKitClient {
    func resetDatastore() throws {
        try Tips.resetDatastore()
    }

    func hideAllTipsForTesting() {
        Tips.hideAllTipsForTesting()
    }

    func showAllTipsForTesting() {
        Tips.showAllTipsForTesting()
    }

    func showTipsForTesting(_ ids: [FeatureTipID]) {
        Tips.showTipsForTesting(ids.map { type(of: $0.tip) })
    }

    func configure() throws {
        // At most one new tip a day, so tips never pile up (ADR 0062).
        try Tips.configure([.displayFrequency(.daily)])
    }

    func donate(_ event: Tips.Event<Tips.EmptyDonation>) {
        Task { await event.donate() }
    }

    func invalidate(
        _ id: FeatureTipID,
        previewID: String?
    ) {
        id.tip(previewID: previewID).invalidate(reason: .actionPerformed)
    }
}
