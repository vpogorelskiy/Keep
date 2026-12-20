import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import HelpApi
@testable import Settings
import SettingsApi
import XCTest

/// The in-place Settings actions report `.succeeded` (toast), `.failed` (alert) or
/// `.skipped` (already running), and always clear their busy flag.
@MainActor
final class SettingsViewModelActionsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SettingsViewModelActionsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)

        let storage = UserDefaultsStorage(defaults: defaults)
        Container.shared.userDefaultsStorage.register { storage }
        Container.shared.appDateFormatter.register {
            AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        }
    }

    override func tearDown() {
        Container.shared.reset()
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Developer › Preview Tips

    func testPreviewTips_AsksTheTipsAndShowsItWasRequested() {
        let previewing = FeatureTipPreviewingSpy()
        let sut = makeSUT(seedDefaultDataUseCase: SeedDefaultDataUseCaseSpy(), featureTipPreviewing: previewing)
        XCTAssertFalse(sut.isTipPreviewRequested)

        sut.previewTipsOnNextTrigger()

        XCTAssertEqual(previewing.previewCount, 1)
        XCTAssertTrue(sut.isTipPreviewRequested)
    }

    func testPreviewTips_WithoutAPreviewer_ShowsNothingRequested() {
        let sut = makeSUT(seedDefaultDataUseCase: SeedDefaultDataUseCaseSpy())

        sut.previewTipsOnNextTrigger()

        XCTAssertFalse(sut.isTipPreviewRequested)
    }

    // MARK: - Add default data

    func testAddDefaultDataSucceeds() async {
        let seed = SeedDefaultDataUseCaseSpy()
        let sut = makeSUT(seedDefaultDataUseCase: seed)

        let result = await sut.addDefaultData()

        XCTAssertEqual(result, .succeeded)
        XCTAssertEqual(seed.executeCount, 1)
        XCTAssertFalse(sut.isAddingDefaultData)
    }

    func testAddDefaultDataFailsWhenSeedingThrows() async {
        let seed = SeedDefaultDataUseCaseSpy(error: TestError.seedFailed)
        let sut = makeSUT(seedDefaultDataUseCase: seed)

        let result = await sut.addDefaultData()

        XCTAssertEqual(result, .failed)
        XCTAssertFalse(sut.isAddingDefaultData)
    }

    func testAddDefaultDataIsSkippedWhileAlreadyRunning() async {
        let seed = SeedDefaultDataUseCaseSpy(isSuspended: true)
        let sut = makeSUT(seedDefaultDataUseCase: seed)

        let first = Task { await sut.addDefaultData() }
        await seed.waitUntilStarted()
        let second = await sut.addDefaultData()
        seed.resume()
        let firstResult = await first.value

        XCTAssertEqual(second, .skipped)
        XCTAssertEqual(firstResult, .succeeded)
        XCTAssertEqual(seed.executeCount, 1)
    }

    // MARK: - Apple Pay row

    func testApplePayRow_followsAvailability() {
        XCTAssertTrue(makeSUT(seedDefaultDataUseCase: SeedDefaultDataUseCaseSpy(), showsApplePay: true).showsApplePay)
        XCTAssertFalse(makeSUT(seedDefaultDataUseCase: SeedDefaultDataUseCaseSpy(), showsApplePay: false).showsApplePay)
    }

    func testApplePayRow_byDefault_onlyOnIOS27() {
        let expected: Bool
        if #available(iOS 27, *) {
            expected = true
        } else {
            expected = false
        }
        XCTAssertEqual(makeSUT(seedDefaultDataUseCase: SeedDefaultDataUseCaseSpy()).showsApplePay, expected)
    }
}

// MARK: - Private Methods

private extension SettingsViewModelActionsTests {
    func makeSUT(
        seedDefaultDataUseCase: SeedDefaultDataUseCase,
        featureTipPreviewing: (any FeatureTipPreviewing)? = nil,
        showsApplePay: Bool = SettingsViewModel.isApplePayAvailable
    ) -> SettingsViewModel {
        SettingsViewModel(
            setDefaultCurrencyUseCase: NoOpUseCase(),
            configureCloudSharingUseCase: NoOpUseCase(),
            disableCloudSharingUseCase: NoOpUseCase(),
            eraseDataUseCase: NoOpUseCase(),
            seedDefaultDataUseCase: seedDefaultDataUseCase,
            appLockSettings: AppLockSettingsFake(),
            featureTipPreviewing: featureTipPreviewing,
            showsApplePay: showsApplePay
        )
    }
}

private enum TestError: Error {
    case seedFailed
}

/// Counts calls, optionally throws, and can hold `execute()` open until `resume()`.
@MainActor
private final class SeedDefaultDataUseCaseSpy: SeedDefaultDataUseCase {
    private(set) var executeCount = 0
    private let error: Error?
    private let isSuspended: Bool
    private var started: CheckedContinuation<Void, Never>?
    private var hasStarted = false
    private var release: CheckedContinuation<Void, Never>?

    init(error: Error? = nil, isSuspended: Bool = false) {
        self.error = error
        self.isSuspended = isSuspended
    }

    nonisolated func execute() async throws {
        try await run()
    }

    func waitUntilStarted() async {
        if hasStarted { return }
        await withCheckedContinuation { started = $0 }
    }

    func resume() {
        release?.resume()
        release = nil
    }

    private func run() async throws {
        executeCount += 1
        hasStarted = true
        started?.resume()
        started = nil
        if isSuspended {
            await withCheckedContinuation { release = $0 }
        }
        if let error { throw error }
    }
}

/// No-op implementation of the Settings use cases these tests don't exercise.
private struct NoOpUseCase: SetDefaultCurrencyUseCase, ConfigureCloudSharingUseCase,
    DisableCloudSharingUseCase, EraseDataUseCase {
    func execute() async throws {}
    func execute(currencyId: String) async {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
