import Foundation
import HelpApi
import Observation
import TipKit

/// The tips being previewed (`FeatureTipPreviewing`, Settings › Developer). A preview is the same tip under
/// a fresh TipKit id, without rules or the daily limit: TipKit can't make a dismissed or invalidated tip
/// eligible again before iOS 26, but a new id is a new tip. The anchors (`TipKitFeatureTipAnchoring`) observe it, so a
/// started preview replaces the tip on screen. Previews last until the app quits.
@MainActor
@Observable
final class FeatureTipPreviews {
    // MARK: - Public Variables

    /// The TipKit id of each tip's current preview.
    private(set) var previewIDs: [FeatureTipID: String] = [:]

    // MARK: - Constructors

    init() {}

    // MARK: - Public Methods

    /// Starts a new preview of the tip: shown at its next trigger, even when an earlier preview was dismissed.
    func start(_ id: FeatureTipID) {
        previewIDs[id] = "\(id.rawValue)\(Constants.previewSeparator)\(UUID().uuidString)"
    }

    /// The tip an anchor shows: the preview while there is one, the tip itself otherwise.
    func tip(for id: FeatureTipID) -> any Tip {
        id.tip(previewID: previewIDs[id])
    }

    // MARK: - Constants

    private enum Constants {
        static let previewSeparator = ".preview."
    }
}
