import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
import FavoritesApi
import HelpApi
import RecurringApi
import TagsApi
import TestSupport
import TransactionsApi
import WalletPaymentsApi
import XCTest
@testable import Transactions

/// Repeat on Add, Edit and Copy transaction: the ↻ control, the Repeat sheet's
/// working copy and saving with a rule.
@MainActor
final class AddTransactionSheetRepeatTests: XCTestCase {
    // MARK: - Public Variables

    var observeAccounts: MockObserveAccountsUseCase!
    var observeCategories: MockObserveCategoriesUseCase!
    var getTransactions: MockGetTransactionsUseCase!
    var createTransaction: MockCreateTransactionUseCase!
    var updateTransaction: MockUpdateTransactionUseCase!
    var drafts: MockDraftStore!
    var saveFavorite: MockSaveFavoriteFromTransactionUseCase!
    var saveWithRepeat: MockSaveTransactionWithRepeatUseCase!
    var runner: FakeRecurringOccurrencesRunner!

    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        StorageKeyStubs.register()
        observeAccounts = MockObserveAccountsUseCase()
        observeCategories = MockObserveCategoriesUseCase()
        getTransactions = MockGetTransactionsUseCase()
        createTransaction = MockCreateTransactionUseCase()
        updateTransaction = MockUpdateTransactionUseCase()
        drafts = MockDraftStore()
        saveFavorite = MockSaveFavoriteFromTransactionUseCase()
        saveWithRepeat = MockSaveTransactionWithRepeatUseCase()
        runner = FakeRecurringOccurrencesRunner()

        observeAccounts.send([
            Account(id: "account-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "banknote", color: "#FF0000")
        ])
        observeCategories.send([
            SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cart")
        ])
        var userDefaults = MockUserDefaultsStorage()
        userDefaults.defaultCurrencyId = "USD"
        let storage = userDefaults
        let getTransactions = getTransactions!
        let createTransaction = createTransaction!
        let updateTransaction = updateTransaction!
        let drafts = drafts!
        Container.shared.userDefaultsStorage.register { storage }
        Container.shared.getTransactionsUseCase.register { getTransactions }
        Container.shared.createTransactionUseCase.register { createTransaction }
        Container.shared.updateTransactionUseCase.register { updateTransaction }
        Container.shared.getDraftsUseCase.register { MockGetDraftsUseCase(store: drafts) }
        Container.shared.confirmDraftUseCase.register { MockConfirmDraftUseCase(store: drafts) }
        Container.shared.deleteDraftUseCase.register { MockDeleteDraftUseCase(store: drafts) }
        let saveGroup = MockSaveGroupTransactionUseCase()
        Container.shared.saveGroupTransactionUseCase.register { saveGroup }
    }

    override func tearDown() {
        Container.shared.reset()
        observeAccounts = nil
        observeCategories = nil
        getTransactions = nil
        createTransaction = nil
        updateTransaction = nil
        drafts = nil
        saveFavorite = nil
        saveWithRepeat = nil
        runner = nil
        super.tearDown()
    }

    // MARK: - ↻ visibility

    func testAddExpense_ShowsRepeatOff() async {
        let sut = await makeLoadedSut()

        XCTAssertEqual(sut.state.repeatButton, .init(isOn: false, title: nil))
    }

    func testIncome_ShowsRepeat() async {
        let sut = await makeLoadedSut()

        sut.setType(.income)

        XCTAssertNotNil(sut.state.repeatButton)
    }

    func testTransfer_HidesRepeat_AndSwitchingBackRestoresTheSettings() async {
        let sut = await makeLoadedSut()
        sut.applyRepeat(RepeatSettings(frequency: .weekly, interval: 2))

        sut.setType(.transfer)
        XCTAssertNil(sut.state.repeatButton)

        sut.setType(.expense)
        XCTAssertEqual(sut.state.repeatButton, .init(isOn: true, title: "Every 2 weeks"))
    }

    func testSplitMode_HidesRepeat() async {
        let sut = await makeLoadedSut()
        sut.setFromAmount("30")

        sut.beginSplit()

        XCTAssertNil(sut.state.repeatButton)
    }

    func testEditDraft_HidesRepeat() async {
        drafts.drafts = [Transaction(id: "draft-1", type: .expense, fromAmount: 5, fromAccountId: "account-1", date: Date(), isDraft: true)]

        let sut = await makeLoadedSut(mode: .editDraft(draftId: "draft-1"))

        XCTAssertNil(sut.state.repeatButton)
    }

    func testEditAndCopy_OpenWithRepeatOff() async {
        seedTransaction()

        let edit = await makeLoadedSut(mode: .edit(transactionId: "tx-1"))
        let copy = await makeLoadedSut(mode: .copy(transactionId: "tx-1"))

        XCTAssertEqual(edit.state.repeatButton, .init(isOn: false, title: nil))
        XCTAssertEqual(copy.state.repeatButton, .init(isOn: false, title: nil))
        XCTAssertNil(edit.repeatSettings)
        XCTAssertNil(copy.repeatSettings)
    }

    // MARK: - Working copy (AC2)

    func testConfirm_AppliesTheWorkingCopy() async {
        let sut = await makeLoadedSut()
        // ✓ on the Repeat sheet hands over its working copy (RecurringTests: `RepeatSettingsViewModelTests`).
        sut.applyRepeat(RepeatSettings(frequency: .yearly))

        XCTAssertEqual(sut.state.repeatButton, .init(isOn: true, title: "Yearly"))
        XCTAssertEqual(sut.repeatSettings?.frequency, .yearly)
    }

    func testClose_KeepsThePreviousSettings() async {
        let sut = await makeLoadedSut()
        sut.applyRepeat(RepeatSettings(frequency: .monthly))

        // ✕ on the Repeat sheet drops its working copy without calling `applyRepeat`.

        XCTAssertEqual(sut.state.repeatButton, .init(isOn: true, title: "Monthly"))
        XCTAssertEqual(sut.repeatSheetStart.settings?.frequency, .monthly, "the next sheet starts from the applied settings")
    }

    func testNeverAndConfirm_TurnsRepeatOff() async {
        let sut = await makeLoadedSut()
        sut.applyRepeat(RepeatSettings(frequency: .monthly))

        // Never on the Repeat sheet hands over nil.
        sut.applyRepeat(nil)

        XCTAssertEqual(sut.state.repeatButton, .init(isOn: false, title: nil))
        XCTAssertNil(sut.repeatSettings)
    }

    func testRepeatSheet_StartsFromTheTransactionsDate() async throws {
        let sut = await makeLoadedSut()
        let date = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -3, to: Date()))
        sut.setDate(date)

        XCTAssertEqual(sut.repeatSheetStart.startDate, date)
    }

    // MARK: - Save

    func testSave_RepeatOff_SavesWithoutARule() async {
        let sut = await makeLoadedSut()
        sut.setFromAmount("10")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(createTransaction.createdTransactions.count, 1)
        XCTAssertTrue(saveWithRepeat.calls.isEmpty)
    }

    func testSave_AddWithRepeat_SavesWithTheRule_AndGeneratesOccurrences() async throws {
        saveWithRepeat.savedId = "occurrence-id"
        let sut = await makeLoadedSut()
        sut.setFromAmount("900")
        sut.useName("Rent")
        let settings = RepeatSettings(frequency: .monthly, remindsOnDueDay: true)
        sut.applyRepeat(settings)

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(saveWithRepeat.calls.first)
        XCTAssertEqual(call.origin, .add)
        XCTAssertEqual(call.settings, settings)
        XCTAssertEqual(call.transaction.fromAmount, 900)
        XCTAssertTrue(createTransaction.createdTransactions.isEmpty, "the use case saves the transaction")
        XCTAssertNil(sut.afterSaveFailureMessage)
        await waitUntil { self.runner.runNowCount == 1 }
        // The named favorite is saved from the transaction as saved, under its occurrence id.
        let favoriteCall = try XCTUnwrap(saveFavorite.calls.first)
        XCTAssertEqual(favoriteCall.transaction.id, "occurrence-id")
        XCTAssertEqual(favoriteCall.target, .new(name: "Rent"))
        XCTAssertNil(call.transaction.description)
    }

    func testSave_CopyWithRepeat_UsesTheCopyOrigin() async throws {
        seedTransaction()
        let sut = await makeLoadedSut(mode: .copy(transactionId: "tx-1"))
        sut.applyRepeat(RepeatSettings(frequency: .weekly))

        _ = await sut.saveTransaction()

        XCTAssertEqual(saveWithRepeat.calls.first?.origin, .copy)
        XCTAssertNotEqual(saveWithRepeat.calls.first?.transaction.id, "tx-1")
    }

    func testSave_EditWithRepeat_KeepsTheIdAndUsesTheEditOrigin() async throws {
        seedTransaction()
        let sut = await makeLoadedSut(mode: .edit(transactionId: "tx-1"))
        sut.applyRepeat(RepeatSettings(frequency: .weekly))

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(saveWithRepeat.calls.first)
        XCTAssertEqual(call.origin, .edit)
        XCTAssertEqual(call.transaction.id, "tx-1")
        XCTAssertTrue(updateTransaction.updatedTransactions.isEmpty, "the use case updates the transaction")
    }

    func testSave_RuleFailed_KeepsTheTransaction_AndShowsTheToast() async {
        saveWithRepeat.outcome = .ruleFailed
        let sut = await makeLoadedSut()
        sut.setFromAmount("10")
        sut.applyRepeat(RepeatSettings(frequency: .monthly))

        let success = await sut.saveTransaction()

        XCTAssertTrue(success, "the transaction is saved; the sheet closes")
        XCTAssertEqual(sut.afterSaveFailureMessage, Strings.Common.repeatSaveFailed)
        XCTAssertNil(sut.state.error)
        // Let a generator run that shouldn't happen get the chance to.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(runner.runNowCount, 0)
    }

    func testSave_ReminderFailed_ShowsTheToast_ClosesAndStillGenerates() async {
        saveWithRepeat.outcome = .reminderFailed
        let sut = await makeLoadedSut()
        sut.setFromAmount("10")
        sut.applyRepeat(RepeatSettings(frequency: .monthly, remindsOnDueDay: true))

        let success = await sut.saveTransaction()

        XCTAssertTrue(success, "the transaction and rule are saved; the sheet closes so a second Save can't add another rule")
        XCTAssertEqual(sut.afterSaveFailureMessage, Strings.Common.repeatReminderSaveFailed)
        XCTAssertNil(sut.state.error)
        await waitUntil { self.runner.runNowCount == 1 }
    }

    func testSave_TransactionFails_ShowsTheError() async {
        saveWithRepeat.transactionError = MockRepeatError.failed
        let sut = await makeLoadedSut()
        sut.setFromAmount("10")
        sut.applyRepeat(RepeatSettings(frequency: .monthly))

        let success = await sut.saveTransaction()

        XCTAssertFalse(success)
        XCTAssertNotNil(sut.state.error)
    }

    func testSave_TransferWithHiddenRepeat_SavesWithoutARule() async {
        observeAccounts.send([
            Account(id: "account-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "banknote", color: "#FF0000"),
            Account(id: "account-2", name: "Bank", type: .cash, currencyCode: "USD", icon: "banknote", color: "#00FF00")
        ])
        let sut = await makeLoadedSut()
        sut.applyRepeat(RepeatSettings(frequency: .monthly))
        sut.setType(.transfer)
        sut.setFromAmount("10")
        sut.setToAccountId(accountId: "account-2")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(saveWithRepeat.calls.isEmpty)
        XCTAssertEqual(createTransaction.createdTransactions.first?.type, .transfer)
    }
}

// MARK: - Private Methods

private extension AddTransactionSheetRepeatTests {
    struct Deps: AddTransactionSheetViewModelDeps {
        let observeAccountsUseCase: ObserveAccountsUseCase
        let observeCategoriesUseCase: ObserveCategoriesUseCase
        let observeFavoritesUseCase: ObserveFavoritesUseCase
        let saveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase
        let getRecentTagsUseCase: GetRecentTagsUseCase
        let recordTagUsageUseCase: RecordTagUsageUseCase
        let getTagsUseCase: GetTagsUseCase
        let getCurrenciesUseCase: GetCurrenciesUseCase
        let saveTransactionWithRepeatUseCase: SaveTransactionWithRepeatUseCase
        let recurringOccurrences: any RecurringOccurrencesRunning
        let walletCardStore: any WalletCardStoring = FakeWalletCardStore()
        let featureTipEvents: any FeatureTipEventReporting
    }

    func makeLoadedSut(mode: AddTransactionSheetViewModel.Mode = .create()) async -> AddTransactionSheetViewModel {
        let currencies = MockGetCurrenciesUseCase()
        currencies.currencies = [Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1)]
        let sut = AddTransactionSheetViewModel(
            deps: Deps(
                observeAccountsUseCase: observeAccounts,
                observeCategoriesUseCase: observeCategories,
                observeFavoritesUseCase: MockObserveFavoritesUseCase(),
                saveFavoriteFromTransactionUseCase: saveFavorite,
                getRecentTagsUseCase: MockGetRecentTagsUseCase(),
                recordTagUsageUseCase: MockRecordTagUsageUseCase(),
                getTagsUseCase: MockGetTagsUseCase(),
                getCurrenciesUseCase: currencies,
                saveTransactionWithRepeatUseCase: saveWithRepeat,
                recurringOccurrences: runner,
                featureTipEvents: MockFeatureTipEventReporter()
            ),
            mode: mode
        )
        await waitUntil { !sut.isLoading }
        return sut
    }

    func seedTransaction() {
        getTransactions.transactionsToReturn = [
            Transaction(
                id: "tx-1",
                type: .expense,
                fromAmount: 20,
                fromAccountId: "account-1",
                categoryId: "food",
                description: "Rent",
                date: Date()
            )
        ]
    }
}
