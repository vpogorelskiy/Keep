import Icons

final class MockRecordIconUsageUseCase: RecordIconUsageUseCase {
    // MARK: - Public Variables

    private(set) var recordedIconIds: [String] = []

    // MARK: - Public Methods

    func execute(iconId: String) {
        recordedIconIds.append(iconId)
    }
}
