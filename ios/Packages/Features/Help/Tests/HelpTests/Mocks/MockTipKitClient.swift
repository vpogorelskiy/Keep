import HelpApi
import TipKit
@testable import Help

/// Records the TipKit calls in order; `configure()` and `resetDatastore()` throw when told to.
final class MockTipKitClient: TipKitClient {
    enum Call: Equatable {
        case resetDatastore
        case hideAllTipsForTesting
        case showAllTipsForTesting
        case showTipsForTesting([FeatureTipID])
        case configure
        case donate(eventID: String)
        case invalidate(FeatureTipID, previewID: String?)
    }

    struct Failure: Error {}

    private(set) var calls: [Call] = []
    var configureFails = false
    var resetFails = false

    func resetDatastore() throws {
        calls.append(.resetDatastore)
        if resetFails { throw Failure() }
    }

    func hideAllTipsForTesting() {
        calls.append(.hideAllTipsForTesting)
    }

    func showAllTipsForTesting() {
        calls.append(.showAllTipsForTesting)
    }

    func showTipsForTesting(_ ids: [FeatureTipID]) {
        calls.append(.showTipsForTesting(ids))
    }

    func configure() throws {
        calls.append(.configure)
        if configureFails { throw Failure() }
    }

    func donate(_ event: Tips.Event<Tips.EmptyDonation>) {
        calls.append(.donate(eventID: event.id))
    }

    func invalidate(
        _ id: FeatureTipID,
        previewID: String?
    ) {
        calls.append(.invalidate(id, previewID: previewID))
    }
}
