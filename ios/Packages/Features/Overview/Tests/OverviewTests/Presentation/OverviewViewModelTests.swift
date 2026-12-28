import AccountsApi
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Observation
import TestSupport
import TransactionsApi
import XCTest
@testable import Overview

@MainActor
final class OverviewViewModelTests: XCTestCase {
    var sut: OverviewViewModel!
    var mockAggregates: MockTransactionAggregates!
    var mockGetTopLevelCategories: MockGetTopLevelCategoriesUseCase!
    var mockGetSubcategories: MockGetSubcategoriesUseCase!
    var mockGetCategories: MockGetCategoriesUseCase!
    var mockGetCurrencies: MockGetCurrenciesUseCase!
    var mockGetAccounts: MockGetAccountsUseCase!
    var mockGetDateBounds: MockGetTransactionDateBoundsUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!
    var transactions: ValueBroadcast<[Transaction]>!
    var categories: ValueBroadcast<[SpendingCategory]>!
    var currencies: AsyncStreamStub<[Currency]>!
    var accounts: AsyncStreamStub<[Account]>!
    var appCalendar: AppCalendar!
    var appDateFormatter: AppDateFormatter!
    /// Stands in for the screen's `.task`.
    var observation: Task<Void, Never>?

    override func setUp() {
        super.setUp()
        mockAggregates = MockTransactionAggregates()
        mockGetTopLevelCategories = MockGetTopLevelCategoriesUseCase()
        mockGetSubcategories = MockGetSubcategoriesUseCase()
        mockGetCategories = MockGetCategoriesUseCase()
        mockGetCurrencies = MockGetCurrenciesUseCase()
        mockGetAccounts = MockGetAccountsUseCase()
        mockGetDateBounds = MockGetTransactionDateBoundsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        mockUserDefaults.defaultCurrencyId = "USD"
        // Unbounded: a change sent right after the subscription must not replace the unread first value,
        // which the view model compares it with.
        transactions = ValueBroadcast([], bufferingPolicy: .unbounded)
        categories = ValueBroadcast([], bufferingPolicy: .unbounded)
        currencies = AsyncStreamStub([])
        accounts = AsyncStreamStub([])
        appCalendar = AppCalendar(storage: mockUserDefaults)
        appDateFormatter = AppDateFormatter(storage: mockUserDefaults)
    }

    override func tearDown() {
        observation?.cancel()
        observation = nil
        sut = nil
        transactions = nil
        categories = nil
        currencies = nil
        accounts = nil
        appCalendar = nil
        appDateFormatter = nil
        mockAggregates = nil
        mockGetTopLevelCategories = nil
        mockGetSubcategories = nil
        mockGetCategories = nil
        mockGetCurrencies = nil
        mockGetAccounts = nil
        mockGetDateBounds = nil
        mockUserDefaults = nil
        super.tearDown()
    }

    func testLoadData_AggregatesByRootCategory() async throws {
        // Given
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil)
        let transport = SpendingCategory(id: "transport", name: "Transport", parentCategoryId: nil)
        mockGetTopLevelCategories.categoriesToReturn = [food, transport]
        mockGetCategories.categoriesToReturn = [food, transport]

        let account = Account(id: "acc1", name: "Bank", type: .cash, currencyCode: "USD", initialBalance: 0, icon: nil, color: nil)
        mockGetAccounts.accountsToReturn = [account]
        mockGetCurrencies.currenciesToReturn = [Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 1.0)]

        let now = Date()
        mockAggregates.transactionsToReturn = [
            Transaction(id: "t1", type: .expense, fromAmount: 50, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: now),
            Transaction(id: "t2", type: .expense, fromAmount: 30, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: now),
            Transaction(id: "t3", type: .expense, fromAmount: 20, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "transport", date: now)
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertEqual(sut.categorySpendings.count, 2)
        let foodSpending = sut.categorySpendings.first { $0.category.id == "food" }
        let transportSpending = sut.categorySpendings.first { $0.category.id == "transport" }
        XCTAssertEqual(foodSpending?.amount, -80)
        XCTAssertEqual(transportSpending?.amount, -20)
        XCTAssertEqual(sut.totalAmount, -100)
    }

    func testLoadData_ConvertedAmountsAreSummedBeforeRounding() async throws {
        // Given: each 1 PLN converts to 0.33333… USD; rounding each one first would total 0.9999.
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil)
        mockGetTopLevelCategories.categoriesToReturn = [food]
        mockGetCategories.categoriesToReturn = [food]
        let account = Account(id: "acc1", name: "Bank", type: .cash, currencyCode: "PLN", initialBalance: 0, icon: nil, color: nil)
        mockGetAccounts.accountsToReturn = [account]
        mockGetCurrencies.currenciesToReturn = [
            Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 1.0),
            Currency(id: "PLN", name: "PLN", symbol: "zł", country: "PL", exchangeRate: 3.0)
        ]
        let now = Date()
        mockAggregates.transactionsToReturn = (1...3).map { index in
            Transaction(id: "t\(index)", type: .expense, fromAmount: 1, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: now)
        }

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertEqual(sut.categorySpendings.first?.amount, -1)
        XCTAssertEqual(sut.totalAmount, -1)
    }

    func testDefaultPeriodIsCurrentMonth() {
        createSUT()

        let components = Calendar.current.dateComponents([.year, .month], from: Date())
        XCTAssertEqual(sut.selectedPeriod, .month(components.month!, year: components.year!))
        XCTAssertEqual(sut.dateSwitcherViewModel.availablePeriods, [.week, .month, .year, .custom, .allTime])
    }

    func testLoadData_BuildsBreakdownWithPercentages() async throws {
        // Given
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil)
        let transport = SpendingCategory(id: "transport", name: "Transport", parentCategoryId: nil)
        mockGetTopLevelCategories.categoriesToReturn = [food, transport]
        mockGetCategories.categoriesToReturn = [food, transport]
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
        mockAggregates.transactionsToReturn = [
            Transaction(id: "t1", type: .expense, fromAmount: 75, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: Date()),
            Transaction(id: "t2", type: .expense, fromAmount: 25, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "transport", date: Date())
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertEqual(sut.breakdown.rows.map(\.percent), [75, 25])
        XCTAssertEqual(sut.breakdown.slices.count, 2)
    }

    // MARK: - Chart mode

    func testSelectType_ShowsOnlyCategoriesOfThatType() async throws {
        // Given
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, type: .expense)
        let salary = SpendingCategory(id: "salary", name: "Salary", parentCategoryId: nil, type: .income)
        mockGetTopLevelCategories.categoriesToReturn = [food, salary]
        mockGetCategories.categoriesToReturn = [food, salary]
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
        mockAggregates.transactionsToReturn = [
            Transaction(id: "t1", type: .expense, fromAmount: 30, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: Date()),
            Transaction(id: "t2", type: .income, fromAmount: 0, toAmount: 100, fromAccountId: "", toAccountId: "acc1", categoryId: "salary", date: Date())
        ]

        // When: expense is the default selection
        createSUT()

        // Then
        await waitUntil { self.sut.categorySpendings.map(\.category.id) == ["food"] }

        // When
        await sut.selectType(.income)

        // Then
        XCTAssertEqual(sut.categorySpendings.map(\.category.id), ["salary"])

        // When
        await sut.selectType(.expense)

        // Then
        XCTAssertEqual(sut.categorySpendings.map(\.category.id), ["food"])
    }

    func testChartModeDefaultsToDonut() {
        createSUT()
        XCTAssertEqual(sut.chartMode, .donut)
        XCTAssertFalse(sut.showsLineChart)
    }

    func testToggleChartModeIsRemembered() async {
        createSUT()

        await sut.toggleChartMode()

        XCTAssertEqual(sut.chartMode, .line)
        XCTAssertEqual(mockUserDefaults.value(forKey: "overview.chartMode") as String?, "line")

        createSUT()
        XCTAssertEqual(sut.chartMode, .line, "A new screen starts in the remembered mode")
    }

    func testDrillDownAlwaysShowsDonut() {
        mockUserDefaults.set("line", forKey: "overview.chartMode")

        createSUT(parentCategoryId: "food")

        XCTAssertFalse(sut.showsLineChart)
    }

    func testToggleTrendLineHidesAndShowsIt() {
        createSUT()
        XCTAssertEqual(sut.visibleTrendLines, TrendLine.allCases)

        sut.toggleTrendLine(.balance)
        XCTAssertEqual(sut.visibleTrendLines, [.income, .expense, .cashFlow])

        sut.toggleTrendLine(.balance)
        XCTAssertEqual(sut.visibleTrendLines, TrendLine.allCases)
    }

    // MARK: - Trends

    func testLineMode_LoadsTrendsFromTransactionsAndBalances() async throws {
        // Given: 1000 initial balance, +500 income and -120 expense this month.
        mockUserDefaults.set("line", forKey: "overview.chartMode")
        mockGetAccounts.accountsToReturn = [usdAccount(initialBalance: 1000, transactionsBalance: 380)]
        mockGetCurrencies.currenciesToReturn = [usd]
        let today = Date()
        mockAggregates.transactionsToReturn = [
            Transaction(id: "i1", type: .income, fromAmount: 0, toAmount: 500, fromAccountId: "", toAccountId: "acc1", categoryId: "salary", date: today),
            Transaction(id: "e1", type: .expense, fromAmount: 120, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: today),
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertEqual(sut.trends.summary(for: .income)?.amount, 500)
        XCTAssertEqual(sut.trends.summary(for: .expense)?.amount, 120)
        XCTAssertEqual(sut.trends.summary(for: .cashFlow)?.amount, 380)
        XCTAssertEqual(sut.trends.summary(for: .balance)?.amount, 1380)
        XCTAssertEqual(sut.trends.points(for: .balance).last?.value, 1380)
        XCTAssertEqual(
            try XCTUnwrap(sut.trends.summary(for: .balance)?.change),
            0.38,
            accuracy: 0.0001,
            "1380 vs 1000 at the end of last month"
        )
    }

    func testLineMode_BalanceIgnoresExcludedAccountsAndCountsSplitPartsOnce() async throws {
        // Given: an included and an excluded account, and a split expense.
        mockUserDefaults.set("line", forKey: "overview.chartMode")
        var savings = usdAccount(id: "savings", initialBalance: 5000)
        savings.isIncludedInTotal = false
        // acc1: 1000 initial − 100 split expense + 200 transfer in.
        mockGetAccounts.accountsToReturn = [usdAccount(initialBalance: 1000, transactionsBalance: 100), savings]
        mockGetCurrencies.currenciesToReturn = [usd]
        let today = Date()
        mockAggregates.transactionsToReturn = [
            Transaction(id: "c1", type: .expense, fromAmount: 60, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: today, groupId: "g1"),
            Transaction(id: "c2", type: .expense, fromAmount: 40, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "home", date: today, groupId: "g1"),
            Transaction(id: "t1", type: .transfer, fromAmount: 200, toAmount: 200, fromAccountId: "savings", toAccountId: "acc1", date: today),
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertEqual(sut.trends.summary(for: .expense)?.amount, 100, "The split's parts count once each")
        XCTAssertEqual(sut.trends.summary(for: .balance)?.amount, 1100, "Only the included account counts")
        XCTAssertEqual(
            try XCTUnwrap(sut.trends.summary(for: .balance)?.change),
            0.1,
            accuracy: 0.0001,
            "1100 vs 1000: the split's parts (−100) and the transfer in (+200) count once"
        )
    }

    func testLineMode_ReadsTheBalanceAtEachDayAndFlowsOverTheWholePeriod() async throws {
        // Given: today is Oct 20, 2026; 1000 initial balance, +500 on Oct 5 and a future-dated −200 on Oct 25.
        mockUserDefaults.set("line", forKey: "overview.chartMode")
        mockGetAccounts.accountsToReturn = [usdAccount(initialBalance: 1000)]
        mockGetCurrencies.currenciesToReturn = [usd]
        let october = { (day: Int, hour: Int) in
            Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
        }
        mockAggregates.transactionsToReturn = [
            Transaction(id: "i1", type: .income, fromAmount: 0, toAmount: 500, fromAccountId: "", toAccountId: "acc1", categoryId: "salary", date: october(5, 10)),
            Transaction(id: "e1", type: .expense, fromAmount: 200, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: october(25, 10))
        ]

        // When
        createSUT(initialSelectedPeriod: .month(10, year: 2026), now: { october(20, 12) })
        await waitUntil { self.sut.hasLoaded }

        // Then
        let balances = sut.trends.points(for: .balance).map(\.value)
        XCTAssertEqual(balances.count, 20, "Oct 1…20")
        XCTAssertEqual(balances[3], 1000, "end of Oct 4")
        XCTAssertEqual(balances[4], 1500, "end of Oct 5")
        XCTAssertEqual(sut.trends.summary(for: .balance)?.amount, 1500, "the future expense hasn't happened yet")
        XCTAssertEqual(sut.trends.summary(for: .expense)?.amount, 200, "the period's flows include it")
        XCTAssertEqual(sut.trends.points(for: .expense).last?.value, 0, "not by today")
    }

    func testLoadData_CountsEachSplitPartUnderItsCategory() async throws {
        // Given a split (its parts share a groupId, each with its own category) plus a standalone
        // expense: the chart sums parts and standalones.
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil)
        let transport = SpendingCategory(id: "transport", name: "Transport", parentCategoryId: nil)
        mockGetTopLevelCategories.categoriesToReturn = [food, transport]
        mockGetCategories.categoriesToReturn = [food, transport]

        let account = Account(id: "acc1", name: "Bank", type: .cash, currencyCode: "USD", initialBalance: 0, icon: nil, color: nil)
        mockGetAccounts.accountsToReturn = [account]
        mockGetCurrencies.currenciesToReturn = [Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 1.0)]

        let now = Date()
        mockAggregates.transactionsToReturn = [
            // The parts of a split, each with its category.
            Transaction(id: "child-1", type: .expense, fromAmount: 40, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: now, groupId: "group-1"),
            Transaction(id: "child-2", type: .expense, fromAmount: 60, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "transport", date: now, groupId: "group-1"),
            // Standalone expense.
            Transaction(id: "flat-1", type: .expense, fromAmount: 20, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: "food", date: now)
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        let foodSpending = sut.categorySpendings.first { $0.category.id == "food" }
        let transportSpending = sut.categorySpendings.first { $0.category.id == "transport" }
        XCTAssertEqual(foodSpending?.amount, -60, "Food = child-1 (40) + standalone flat-1 (20)")
        XCTAssertEqual(transportSpending?.amount, -60, "Transport = child-2 (60)")
        XCTAssertEqual(sut.totalAmount, -120, "Total = parts + standalone = 100 + 20")
    }

    // MARK: - Previous period title

    func testPreviousPeriodTitle_Year() {
        createSUT(initialSelectedPeriod: .year(2026))
        XCTAssertEqual(sut.previousPeriodTitle, "2025")
    }

    func testPreviousPeriodTitle_MonthInTheSameYearHasNoYear() {
        createSUT(initialSelectedPeriod: .month(10, year: 2026))
        XCTAssertEqual(sut.previousPeriodTitle, monthTitle(month: 9, year: 2026, template: "LLLL"))
    }

    func testPreviousPeriodTitle_JanuaryShowsTheYearOfDecember() {
        createSUT(initialSelectedPeriod: .month(1, year: 2026))
        XCTAssertEqual(sut.previousPeriodTitle, monthTitle(month: 12, year: 2025, template: "LLLLyyyy"))
    }

    func testPreviousPeriodTitle_WeekIsThePreviousWeeksRange() {
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 14, hour: 12))!
        createSUT(initialSelectedPeriod: .week(day))
        let (start, end) = SelectedPeriod.week(day).shifted(by: -1).dateRange()
        let formatter = appDateFormatter!
        XCTAssertEqual(sut.previousPeriodTitle, "\(formatter.string(fromDay: start)) – \(formatter.string(fromDay: end))")
    }

    func testPreviousPeriodTitle_CustomIsThePrecedingRangeOfEqualLength() {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 1))!
        let end = calendar.date(from: DateComponents(year: 2026, month: 10, day: 15))!
        createSUT(initialSelectedPeriod: .custom(start: start, end: end))
        let formatter = appDateFormatter!
        let expectedStart = calendar.date(from: DateComponents(year: 2026, month: 9, day: 16))!
        let expectedEnd = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30))!
        XCTAssertEqual(sut.previousPeriodTitle, "\(formatter.string(fromDay: expectedStart)) – \(formatter.string(fromDay: expectedEnd))")
    }

    func testPreviousPeriodTitle_AllTimeHasNone() {
        createSUT(initialSelectedPeriod: .allTime)
        XCTAssertNil(sut.previousPeriodTitle)
    }

    // MARK: - All time

    func testAllTime_LoadsTheBoundsIntoTheSwitcherTitle() async throws {
        let calendar = Calendar.current
        let first = calendar.date(from: DateComponents(year: 2022, month: 1, day: 3, hour: 9))!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 19, hour: 12))!
        mockGetDateBounds.boundsToReturn = DateInterval(start: first, end: now.addingTimeInterval(-86400 * 30))

        createSUT(initialSelectedPeriod: .allTime, now: { now })
        await waitUntil { self.sut.hasLoaded }

        let formatter = appDateFormatter!
        XCTAssertEqual(
            sut.dateSwitcherViewModel.formattedDate,
            "\(formatter.string(fromDay: first)) – \(formatter.string(fromDay: now))",
            "from the first transaction to today"
        )
        XCTAssertEqual(mockGetDateBounds.predicatesPassed.count, 1)
    }

    func testAllTime_WithoutTransactionsReadsAllTime() async throws {
        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.sut.hasLoaded }

        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, DatePeriod.allTime.localizedName)
    }

    func testAllTime_BreakdownCoversEveryTransaction() async throws {
        let food = SpendingCategory(id: "food", name: "Food", parentCategoryId: nil)
        mockGetTopLevelCategories.categoriesToReturn = [food]
        mockGetCategories.categoriesToReturn = [food]
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
        let old = Calendar.current.date(from: DateComponents(year: 2015, month: 6, day: 1))!
        mockAggregates.transactionsToReturn = [expense("old", 40, category: "food", date: old), expense("new", 10, category: "food")]
        mockGetDateBounds.boundsToReturn = DateInterval(start: old, end: Date())

        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.sut.hasLoaded }

        XCTAssertEqual(sut.totalAmount, Amount(-50))
    }

    func testAllTime_LineChartHasNoComparison() async throws {
        mockUserDefaults.set("line", forKey: "overview.chartMode")
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
        let old = Calendar.current.date(from: DateComponents(year: 2023, month: 6, day: 1))!
        mockAggregates.transactionsToReturn = [expense("old", 40, category: "food", date: old)]
        mockGetDateBounds.boundsToReturn = DateInterval(start: old, end: old)

        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.sut.hasLoaded }

        XCTAssertEqual(sut.trends.granularity, .year)
        XCTAssertEqual(sut.trends.summary(for: .expense)?.amount, 40)
        XCTAssertTrue(sut.trends.summaries.allSatisfy { $0.change == nil })
    }

    func testAllTime_BoundsFailureShowsTheLoadError() async throws {
        mockGetDateBounds.errorToThrow = NSError(domain: "test", code: 1)

        createSUT(initialSelectedPeriod: .allTime)
        await waitUntil { self.sut.error != nil }

        XCTAssertEqual(sut.dateSwitcherViewModel.formattedDate, DatePeriod.allTime.localizedName)
    }

    // MARK: - First day of week

    func testWeekLoadsTheWeekOfTheFirstWeekdaySetting() async {
        let calendar = appCalendar!
        calendar.setFirstWeekday(.sunday)
        let wednesday = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 28, hour: 12))!

        createSUT(initialSelectedPeriod: .week(wednesday))

        let (start, end) = SelectedPeriod.week(wednesday).dateRange(calendar: calendar.calendar)
        XCTAssertEqual(Calendar.current.component(.weekday, from: start), 1)
        await waitUntil { self.mockAggregates.predicatesPassed.last?.contains(.dateInRange(from: start, to: end)) ?? false }
    }

    func testChangingTheFirstWeekdayReloadsTheCurrentWeek() async {
        let calendar = appCalendar!
        calendar.setFirstWeekday(.monday)
        createSUT(initialSelectedPeriod: .containing(Date(), kind: .week, calendar: calendar.calendar))
        await waitUntil { self.sut.hasLoaded }
        _ = sut.dateSwitcherViewModel // the screen's switcher, which follows the setting

        calendar.setFirstWeekday(.saturday)

        let saturdayWeek = SelectedPeriod.containing(Date(), kind: .week, calendar: calendar.calendar)
        let (start, end) = saturdayWeek.dateRange(calendar: calendar.calendar)
        await waitUntil { self.mockAggregates.predicatesPassed.last?.contains(.dateInRange(from: start, to: end)) ?? false }
        XCTAssertEqual(sut.selectedPeriod, saturdayWeek, "the current week stays the current week")
    }

    func testFirstWeekdayChangedWhileCovered_RebasesTheWeekOnReturn() async {
        // A Sunday: the last day of its week from Monday, the second day of its week from Saturday.
        let sunday = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 12))!
        appCalendar.setFirstWeekday(.monday)
        let mondayWeek = SelectedPeriod.containing(sunday, kind: .week, calendar: appCalendar.calendar)
        createSUT(initialSelectedPeriod: mondayWeek, now: { sunday })
        await waitUntil { self.sut.hasLoaded }
        XCTAssertEqual(sut.dateSwitcherViewModel.selectedPeriod, mondayWeek)
        observation?.cancel()
        await observation?.value

        appCalendar.setFirstWeekday(.saturday)
        XCTAssertEqual(sut.selectedPeriod, mondayWeek, "nothing follows the calendar while covered")
        appear()

        let saturdayWeek = SelectedPeriod.containing(sunday, kind: .week, calendar: appCalendar.calendar)
        await waitUntil { self.sut.selectedPeriod == saturdayWeek }
        let (start, end) = saturdayWeek.dateRange(calendar: appCalendar.calendar)
        await waitUntil { self.mockAggregates.predicatesPassed.last?.contains(.dateInRange(from: start, to: end)) ?? false }
    }

    // MARK: - Changes while the screen stays

    func testNewTransactionReloads() async throws {
        try await givenLoadedFoodAndHome()

        // The "+" sheet over the tab saved a transaction; the screen's `.task` doesn't run again.
        mockAggregates.transactionsToReturn.append(expense("t3", 40, category: "food"))
        transactions.send(mockAggregates.transactionsToReturn)

        await waitUntil { self.sut.totalAmount == -120 }
    }

    func testCategoryChangeAloneReloads() async throws {
        try await givenLoadedFoodAndHome()
        let loads = mockAggregates.predicatesPassed.count

        categories.send([SpendingCategory(id: "food", name: "Groceries", type: .expense)])

        await waitUntil { self.mockAggregates.predicatesPassed.count > loads }
    }

    func testCurrencyOrRateChangeAloneReloads() async throws {
        try await givenLoadedFoodAndHome()
        let loads = mockAggregates.predicatesPassed.count

        currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])

        await waitUntil { self.mockAggregates.predicatesPassed.count > loads }
    }

    func testAccountChangeAloneReloads() async throws {
        try await givenLoadedFoodAndHome()
        let loads = mockAggregates.predicatesPassed.count

        accounts.send([Account(id: "acc1", name: "Cash", type: .cash, currencyCode: "USD")])

        await waitUntil { self.mockAggregates.predicatesPassed.count > loads }
    }

    func testDateFormatChangeRedrawsThePreviousPeriodTitleWithoutReloading() async throws {
        // A week's title names days, so it reads the date format; a month's names only the month,
        // which no format setting changes.
        try await givenLoadedFoodAndHome(weekPeriod: true)
        let loads = mockAggregates.predicatesPassed.count
        let changed = expectation(description: "the title is redrawn")
        withObservationTracking {
            _ = sut.previousPeriodTitle
        } onChange: {
            changed.fulfill()
        }

        appDateFormatter.setFormat(appDateFormatter.format == .systemFull ? .systemShort : .systemFull)

        await fulfillment(of: [changed], timeout: 2)
        // Nothing to wait for: outlast the 300 ms debounce.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(mockAggregates.predicatesPassed.count, loads)
    }

    func testEqualRepeatsDoNotReload() async throws {
        try await givenLoadedFoodAndHome()
        let loads = mockAggregates.predicatesPassed.count

        // A load reads the categories, which sends them again unchanged.
        categories.send(categories.value)
        currencies.send([])
        accounts.send([])

        // Nothing to wait for: outlast the 300 ms debounce.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(mockAggregates.predicatesPassed.count, loads)
    }

    func testDefaultCurrencyChangeConvertsTheFiguresAndTheirCode() async throws {
        try await givenLoadedFoodAndHome()
        XCTAssertEqual(sut.defaultCurrencyCode, "USD")
        mockGetCurrencies.currenciesToReturn = [
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 1),
            Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 2)
        ]

        // Settings is a sheet over the tab.
        mockUserDefaults.defaultCurrencyId = "EUR"
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: nil)

        await waitUntil { self.sut.defaultCurrencyCode == "EUR" }
        XCTAssertEqual(sut.totalAmount, -40, "the code and the converted figures change together")
    }

    func testFirstWeekdayChangeRedrawsThePreviousPeriodTitle() async {
        createSUT(initialSelectedPeriod: .week(Date()))
        await waitUntil { self.sut.hasLoaded }
        let changed = expectation(description: "the title is redrawn")
        withObservationTracking {
            _ = sut.previousPeriodTitle
        } onChange: {
            changed.fulfill()
        }

        appCalendar.setFirstWeekday(appCalendar.firstWeekday == .saturday ? .monday : .saturday)

        await fulfillment(of: [changed], timeout: 2)
    }

    func testReturningToTheScreenLoadsAgain() async throws {
        try await givenLoadedFoodAndHome()
        observation?.cancel()
        await waitUntil { self.accounts.activeStreamCount == 0 && self.currencies.activeStreamCount == 0 }
        mockAggregates.transactionsToReturn.append(expense("t3", 40, category: "food"))

        appear()

        await waitUntil { self.sut.totalAmount == -120 }
    }

    // MARK: - Drill-downs

    func testDrillDownKeepsTheCustomPeriod() {
        let calendar = Calendar.current
        let custom = SelectedPeriod.custom(
            start: calendar.date(from: DateComponents(year: 2026, month: 10, day: 1))!,
            end: calendar.date(from: DateComponents(year: 2026, month: 10, day: 15))!
        )
        createSUT(parentCategoryId: "food", initialSelectedPeriod: custom)

        XCTAssertEqual(sut.selectedPeriod, custom)
        XCTAssertEqual(sut.dateSwitcherViewModel.selectedPeriod, custom)
        XCTAssertFalse(sut.dateSwitcherViewModel.showsArrows)
    }

    func testPreviousPeriodTitle_DayIsTheDayBefore() {
        let day = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 14, hour: 12))!
        createSUT(initialSelectedPeriod: .day(day))
        let previous = Calendar.current.date(byAdding: .day, value: -1, to: day)!
        XCTAssertEqual(sut.previousPeriodTitle, appDateFormatter!.string(fromDay: previous))
    }

    // MARK: - Drill-down

    func testDrillsDownOnlyIntoCategoriesWithSubcategorySpending() async throws {
        // Given: Food has spending on a subcategory; Home's spending is all on Home itself.
        givenFoodAndHomeTree()
        mockAggregates.transactionsToReturn = [
            expense("t1", 30, category: "groceries"),
            expense("t2", 20, category: "home")
        ]

        // When
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        // Then
        XCTAssertTrue(sut.drillsDown(into: food))
        XCTAssertFalse(sut.drillsDown(into: home), "Only Home's own spending: open its transactions directly")
    }

    func testSubcategoryBreakdown_AddsNoSubcategoryRowSoTotalsMatch() async throws {
        // Given: 30 on Groceries, 10 on Restaurants and 25 on Food itself.
        givenFoodAndHomeTree()
        mockGetSubcategories.subcategoriesByParent["food"] = [groceries, restaurants]
        mockAggregates.transactionsToReturn = [
            expense("t1", 30, category: "groceries"),
            expense("t2", 10, category: "restaurants"),
            expense("t3", 25, category: "food")
        ]

        // When
        createSUT(parentCategoryId: "food")
        await waitUntil { self.sut.hasLoaded }

        // Then
        let rows = sut.breakdown.rows.map(\.spending)
        XCTAssertEqual(rows.map(\.category.id), ["groceries", "food", "restaurants"], "Sorted by amount")
        XCTAssertEqual(rows.map(\.isParentOwn), [false, true, false])
        XCTAssertEqual(sut.totalAmount, -65, "Same as Food's row on the main screen")
        XCTAssertEqual(sut.parentSubtreeCategoryIds, ["food", "groceries", "restaurants"])
    }

    func testSubcategoryBreakdown_NoParentRowWhenNothingIsAssignedToTheParent() async throws {
        givenFoodAndHomeTree()
        mockGetSubcategories.subcategoriesByParent["food"] = [groceries, restaurants]
        mockAggregates.transactionsToReturn = [expense("t1", 30, category: "groceries")]

        createSUT(parentCategoryId: "food")
        await waitUntil { self.sut.hasLoaded }

        XCTAssertEqual(sut.breakdown.rows.map(\.spending.category.id), ["groceries"])
    }

    // MARK: - Slice selection

    func testSelectSlice_SelectsMovesTheRowToTheTopAndHighlightsIt() async throws {
        try await givenLoadedFoodAndHome()

        sut.selectSlice(id: "home")

        XCTAssertEqual(sut.selectedSliceId, "home")
        XCTAssertEqual(sut.selectedSlice?.percent, 25)
        XCTAssertEqual(sut.selectedSlice?.magnitude, 20)
        XCTAssertEqual(sut.displayedRows.map(\.id), ["home", "food"])
        XCTAssertEqual(sut.highlightedRowIds, ["home"])
        XCTAssertEqual(sut.selectedSlice.map(sut.name(of:)), "Home")
    }

    func testSelectSlice_TappingTheSameSliceAgainDeselects() async throws {
        try await givenLoadedFoodAndHome()

        sut.selectSlice(id: "home")
        sut.selectSlice(id: "home")

        XCTAssertNil(sut.selectedSliceId)
        XCTAssertNil(sut.selectedSlice)
        XCTAssertEqual(sut.displayedRows.map(\.id), ["food", "home"], "Original order")
        XCTAssertTrue(sut.highlightedRowIds.isEmpty)
    }

    func testSelectSlice_AnotherSliceMovesTheSelection() async throws {
        try await givenLoadedFoodAndHome()

        sut.selectSlice(id: "home")
        sut.selectSlice(id: "food")

        XCTAssertEqual(sut.selectedSliceId, "food")
        XCTAssertEqual(sut.displayedRows.map(\.id), ["food", "home"])
        XCTAssertEqual(sut.highlightedRowIds, ["food"])
    }

    func testSelectSlice_SelectTypeClearsTheSelection() async throws {
        try await givenLoadedFoodAndHome()
        sut.selectSlice(id: "food")

        await sut.selectType(.income)

        XCTAssertNil(sut.selectedSliceId)
    }

    func testSelectSlice_RefreshClearsTheSelection() async throws {
        try await givenLoadedFoodAndHome()
        sut.selectSlice(id: "food")

        await sut.refresh()

        XCTAssertNil(sut.selectedSliceId, "Returning to the screen reloads and starts unselected")
        XCTAssertEqual(sut.displayedRows.map(\.id), ["food", "home"])
    }

    func testSelectSlice_PeriodChangeClearsTheSelection() async throws {
        try await givenLoadedFoodAndHome()
        sut.selectSlice(id: "food")

        sut.dateSwitcherViewModel.selectedPeriod = .year(2020)

        await waitUntil { self.sut.selectedSliceId == nil }
        XCTAssertEqual(sut.selectedPeriod, .year(2020))
    }

    func testSliceName_ParentOwnRowReadsNoSubcategory() async throws {
        givenFoodAndHomeTree()
        mockGetSubcategories.subcategoriesByParent["food"] = [groceries, restaurants]
        mockAggregates.transactionsToReturn = [
            expense("t1", 30, category: "groceries"),
            expense("t2", 25, category: "food")
        ]
        createSUT(parentCategoryId: "food")
        await waitUntil { self.sut.hasLoaded }

        sut.selectSlice(id: "food")

        let slice = try XCTUnwrap(sut.selectedSlice)
        XCTAssertEqual(sut.name(of: slice), Strings.Overview.noSubcategory)
        XCTAssertEqual(sut.displayedRows.map(\.id), ["food", "groceries"])
    }

    func testSliceName_OtherSliceReadsOtherAndHighlightsEveryGroupedRow() async throws {
        let categories = (0..<9).map { SpendingCategory(id: "c\($0)", name: "Category \($0)", parentCategoryId: nil) }
        mockGetTopLevelCategories.categoriesToReturn = categories
        mockGetCategories.categoriesToReturn = categories
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
        mockAggregates.transactionsToReturn = (0..<9).map { index in
            expense("t\(index)", Amount(Decimal(90 - index * 10)), category: "c\(index)")
        }
        createSUT()
        await waitUntil { self.sut.hasLoaded }

        sut.selectSlice(id: CategoryBreakdown.Constants.otherSliceId)

        let slice = try XCTUnwrap(sut.selectedSlice)
        XCTAssertEqual(sut.name(of: slice), Strings.Overview.other)
        XCTAssertEqual(sut.highlightedRowIds, ["c7", "c8"])
        XCTAssertEqual(sut.displayedRows.prefix(2).map(\.id), ["c7", "c8"])
    }
}

// MARK: - Private Methods

private extension OverviewViewModelTests {
    var food: SpendingCategory { SpendingCategory(id: "food", name: "Food", parentCategoryId: nil) }
    var home: SpendingCategory { SpendingCategory(id: "home", name: "Home", parentCategoryId: nil) }
    var groceries: SpendingCategory { SpendingCategory(id: "groceries", name: "Groceries", parentCategoryId: "food") }
    var restaurants: SpendingCategory { SpendingCategory(id: "restaurants", name: "Restaurants", parentCategoryId: "food") }
    var utilities: SpendingCategory { SpendingCategory(id: "utilities", name: "Utilities", parentCategoryId: "home") }

    /// Food (Groceries, Restaurants) and Home (Utilities), one USD account.
    func givenFoodAndHomeTree() {
        mockGetTopLevelCategories.categoriesToReturn = [food, home]
        mockGetCategories.categoriesToReturn = [food, home, groceries, restaurants, utilities]
        mockGetAccounts.accountsToReturn = [usdAccount()]
        mockGetCurrencies.currenciesToReturn = [usd]
    }

    /// Food 60 and Home 20 this month, loaded.
    func givenLoadedFoodAndHome(weekPeriod: Bool = false) async throws {
        givenFoodAndHomeTree()
        mockAggregates.transactionsToReturn = [
            expense("t1", 60, category: "food"),
            expense("t2", 20, category: "home")
        ]
        createSUT(
            initialSelectedPeriod: weekPeriod
                ? .containing(Date(), kind: .week, calendar: appCalendar.calendar)
                : nil
        )
        await waitUntil { self.sut.hasLoaded }
        // The load can finish before the streams are open, and a change sent before that is their first value.
        await waitUntil {
            self.transactions.readerCount == 1 && self.categories.readerCount == 1
                && self.currencies.activeStreamCount == 1 && self.accounts.activeStreamCount == 1
        }
        XCTAssertEqual(sut.breakdown.rows.map(\.id), ["food", "home"])
    }

    /// The same localized month title the view model builds.
    func monthTitle(month: Int, year: Int, template: String) -> String {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: Calendar.current.date(from: DateComponents(year: year, month: month))!)
    }

    func expense(_ id: String, _ amount: Amount, category: String, date: Date = Date()) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: amount, toAmount: 0, fromAccountId: "acc1", toAccountId: "", categoryId: category, date: date)
    }

    struct Deps: OverviewViewModelDeps {
        let getCategoryTotalsUseCase: GetCategoryTotalsUseCase
        let getAccountBalancesUseCase: GetAccountBalancesUseCase
        let getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase
        let getSubcategoriesUseCase: GetSubcategoriesUseCase
        let getCategoriesUseCase: GetCategoriesUseCase
        let getCurrenciesUseCase: GetCurrenciesUseCase
        let getAccountsUseCase: GetAccountsUseCase
        let getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase
        let observeTransactionsUseCase: ObserveTransactionsUseCase
        let observeCategoriesUseCase: ObserveCategoriesUseCase
        let observeCurrenciesUseCase: ObserveCurrenciesUseCase
        let observeAccountsUseCase: ObserveAccountsUseCase
        let userDefaultsStorage: UserDefaultsStorageProtocol
        let appDateFormatter: AppDateFormatter
        let appCalendar: AppCalendar
    }

    struct BroadcastObserveTransactions: ObserveTransactionsUseCase {
        let broadcast: ValueBroadcast<[Transaction]>
        func execute() -> AsyncStream<[Transaction]> { broadcast.updates() }
    }

    struct StubObserveCategories: ObserveCategoriesUseCase {
        let broadcast: ValueBroadcast<[SpendingCategory]>
        func execute() -> AsyncStream<[SpendingCategory]> { broadcast.updates() }
    }

    struct StubObserveCurrencies: ObserveCurrenciesUseCase {
        let stream: AsyncStreamStub<[Currency]>
        func execute() -> AsyncStream<[Currency]> { stream.makeStream() }
    }

    struct StubObserveAccounts: ObserveAccountsUseCase {
        let stream: AsyncStreamStub<[Account]>
        func execute() -> AsyncStream<[Account]> { stream.makeStream() }
    }

    /// Follows the data as the screen does while it's shown.
    func appear() {
        observation?.cancel()
        observation = Task { [sut] in await sut?.observe() }
    }

    func createSUT(
        parentCategoryId: String? = nil,
        initialSelectedPeriod: SelectedPeriod? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        sut = OverviewViewModel(
            deps: Deps(
                getCategoryTotalsUseCase: mockAggregates,
                getAccountBalancesUseCase: mockAggregates,
                getTopLevelCategoriesUseCase: mockGetTopLevelCategories,
                getSubcategoriesUseCase: mockGetSubcategories,
                getCategoriesUseCase: mockGetCategories,
                getCurrenciesUseCase: mockGetCurrencies,
                getAccountsUseCase: mockGetAccounts,
                getTransactionDateBoundsUseCase: mockGetDateBounds,
                observeTransactionsUseCase: BroadcastObserveTransactions(broadcast: transactions),
                observeCategoriesUseCase: StubObserveCategories(broadcast: categories),
                observeCurrenciesUseCase: StubObserveCurrencies(stream: currencies),
                observeAccountsUseCase: StubObserveAccounts(stream: accounts),
                userDefaultsStorage: mockUserDefaults,
                appDateFormatter: appDateFormatter,
                appCalendar: appCalendar
            ),
            parentCategoryId: parentCategoryId,
            initialSelectedPeriod: initialSelectedPeriod,
            now: now
        )
        appear()
    }

    var usd: Currency {
        Currency(id: "USD", name: "USD", symbol: "$", country: "US", exchangeRate: 1.0)
    }

    func usdAccount(id: String = "acc1", initialBalance: Amount = 0, transactionsBalance: Amount = 0) -> Account {
        Account(id: id, name: id, type: .cash, currencyCode: "USD", initialBalance: initialBalance, transactionsBalance: transactionsBalance)
    }
}
