import FactoryKit
import Foundation
import TipKit

/// The tips being previewed (`FeatureTipPreviewing`, Settings › Developer). A preview is the same tip under
/// a fresh TipKit id, without rules or the daily limit: TipKit can't make a dismissed or invalidated tip
/// eligible again before iOS 26, but a new id is a new tip. The anchors (`featureTip`) observe it, so a
/// started preview replaces the tip on screen. Previews last until the app quits.
@MainActor
public final class FeatureTipPreviews: ObservableObject {
    // MARK: - Public Variables

    /// The TipKit id of each tip's current preview.
    @Published public private(set) var previewIDs: [FeatureTipID: String] = [:]

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Starts a new preview of the tip: shown at its next trigger, even when an earlier preview was dismissed.
    public func start(_ id: FeatureTipID) {
        previewIDs[id] = "\(id.rawValue)\(Constants.previewSeparator)\(UUID().uuidString)"
    }

    /// The tip an anchor shows: the preview while there is one, the tip itself otherwise.
    public func tip(for id: FeatureTipID) -> any Tip {
        id.tip(previewID: previewIDs[id])
    }

    // MARK: - Constants

    private enum Constants {
        static let previewSeparator = ".preview."
    }
}

public extension Container {
    /// One per app: the anchors and Help's `FeatureTipsController` share the previews.
    var featureTipPreviews: Factory<FeatureTipPreviews> {
        self { MainActor.assumeIsolated { FeatureTipPreviews() } }
            .singleton
    }
}
