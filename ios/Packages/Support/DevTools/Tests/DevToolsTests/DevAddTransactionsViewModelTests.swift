import CoreDomain
import XCTest
@testable import DevTools

@MainActor
final class DevAddTransactionsViewModelTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var generator: StubGenerator!
    private var loader: StubFixtureLoader!
    private let now = Date(timeIntervalSince1970: 1_773_136_800)

    override func setUp() {
        super.setUp()
        suiteName = "DevAddTransactionsViewModelTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        generator = StubGenerator()
        loader = StubFixtureLoader()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testDefaultsOnFirstOpen() {
        let sut = makeSUT()
        XCTAssertEqual(sut.count, 1)
        XCTAssertEqual(sut.minValue, "0")
        XCTAssertEqual(sut.maxValue, "1000")
        XCTAssertEqual(sut.startDate, now)
        XCTAssertEqual(sut.endDate, now)
        XCTAssertEqual(sut.tags, "")
        XCTAssertEqual(sut.fixtureName, "demo")
        XCTAssertTrue(sut.includeIncomes)
        XCTAssertTrue(sut.includeExpenses)
        XCTAssertTrue(sut.includeTransfers)
        XCTAssertFalse(sut.includeSplits)
    }

    func testCreateShowsCountAndRemembersValues() async {
        let sut = makeSUT()
        sut.count = 3
        sut.minValue = "5,5"
        sut.maxValue = "10"
        sut.tags = "a, b"
        sut.includeTransfers = false
        sut.includeSplits = true
        generator.result = 3

        await sut.create()

        XCTAssertEqual(sut.alert?.title, "3 Transactions added")
        XCTAssertEqual(generator.requests.first?.minValue, Decimal(string: "5.5"))
        XCTAssertEqual(generator.requests.first?.tags, ["a", " b"])
        XCTAssertEqual(generator.requests.first?.types, [.income, .expense])
        XCTAssertEqual(generator.requests.first?.includeSplits, true)

        let reopened = makeSUT()
        XCTAssertEqual(reopened.count, 3)
        XCTAssertEqual(reopened.minValue, "5,5")
        XCTAssertEqual(reopened.maxValue, "10")
        XCTAssertEqual(reopened.tags, "a, b")
        XCTAssertTrue(reopened.includeIncomes)
        XCTAssertTrue(reopened.includeExpenses)
        XCTAssertFalse(reopened.includeTransfers)
        XCTAssertTrue(reopened.includeSplits)
    }

    func testInvalidInputShowsAlertWithoutCreating() async {
        let sut = makeSUT()
        XCTAssertTrue(sut.canCreate)

        let cases: [((DevAddTransactionsViewModel) -> Void, RandomTransactionsError)] = [
            ({ $0.minValue = "50"; $0.maxValue = "10" }, .invalidRange),
            ({ $0.minValue = "0"; $0.maxValue = "abc" }, .invalidValues),
            ({ $0.maxValue = "10"; $0.count = 0 }, .invalidCount),
            ({
                $0.count = 1
                $0.includeIncomes = false
                $0.includeExpenses = false
                $0.includeTransfers = false
            }, .noTypes),
            ({
                $0.includeTransfers = true
                $0.includeSplits = true
            }, .splitsNeedIncomesOrExpenses),
        ]
        for (configure, expected) in cases {
            configure(sut)
            await sut.create()
            XCTAssertEqual(sut.alert?.title, "Error")
            XCTAssertEqual(sut.alert?.message, expected.errorDescription)
        }
        XCTAssertTrue(generator.requests.isEmpty)
    }

    func testLoadFixtureShowsSummaryOrError() async {
        let sut = makeSUT()
        sut.fixtureName = " demo "
        loader.result = .success(FixtureLoadResult(accountsAdded: 3, transactionsAdded: 40))

        await sut.loadFixture()

        XCTAssertEqual(loader.names, ["demo"])
        XCTAssertEqual(sut.alert?.title, "Fixture 'demo' loaded")
        XCTAssertEqual(sut.alert?.message, "40 transactions, 3 accounts added")
        XCTAssertEqual(makeSUT().fixtureName, " demo ")

        loader.result = .failure(FixtureError.fixtureNotFound("nope"))
        await sut.loadFixture()
        XCTAssertEqual(sut.alert?.title, "Error")
    }

    // MARK: - Helpers

    private func makeSUT() -> DevAddTransactionsViewModel {
        DevAddTransactionsViewModel(
            generator: generator, fixtureLoader: loader, userDefaults: defaults, now: { [now] in now }
        )
    }
}

private final class StubGenerator: RandomTransactionsGenerating {
    var result = 0
    private(set) var requests: [RandomTransactionsRequest] = []

    func generate(_ request: RandomTransactionsRequest) async throws -> Int {
        requests.append(request)
        return result
    }
}

private final class StubFixtureLoader: FixtureLoading {
    var result: Result<FixtureLoadResult, Error> = .success(FixtureLoadResult())
    private(set) var names: [String] = []

    func load(named name: String) async throws -> FixtureLoadResult {
        names.append(name)
        return try result.get()
    }
}
