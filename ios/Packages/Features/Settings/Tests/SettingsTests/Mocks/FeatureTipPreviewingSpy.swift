import HelpApi

/// Counts Developer › Preview Tips requests.
@MainActor
final class FeatureTipPreviewingSpy: FeatureTipPreviewing {
    // MARK: - Public Variables

    private(set) var previewCount = 0

    // MARK: - Public Methods

    func previewOnNextTrigger() {
        previewCount += 1
    }
}
