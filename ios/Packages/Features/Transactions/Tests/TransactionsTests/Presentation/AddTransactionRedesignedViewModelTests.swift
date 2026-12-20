import AccountsApi
import Analytics
import Assets
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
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

@MainActor
final class AddTransactionRedesignedViewModelTests: XCTestCase {
    var sut: AddTransactionSheetViewModel!
    var mockObserveAccounts: MockObserveAccountsUseCase!
    var mockObserveCategories: MockObserveCategoriesUseCase!
    var mockSaveFavorite: MockSaveFavoriteFromTransactionUseCase!
    var mockGetTransactions: MockGetTransactionsUseCase!
    var mockCreateTransaction: MockCreateTransactionUseCase!
    var mockDrafts: MockDraftStore!
    var mockUpdateTransaction: MockUpdateTransactionUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!
    var mockGetCurrencies: MockGetCurrenciesUseCase!
    var mockSaveGroup: MockSaveGroupTransactionUseCase!
    var walletCards: FakeWalletCardStore!
    var learnMerchantCategory: FakeLearnMerchantCategoryUseCase!

    override func setUp() {
        super.setUp()
        mockObserveAccounts = MockObserveAccountsUseCase()
        mockObserveCategories = MockObserveCategoriesUseCase()
        mockSaveFavorite = MockSaveFavoriteFromTransactionUseCase()
        mockGetTransactions = MockGetTransactionsUseCase()
        mockCreateTransaction = MockCreateTransactionUseCase()
        mockDrafts = MockDraftStore()
        mockUpdateTransaction = MockUpdateTransactionUseCase()
        mockGetCurrencies = MockGetCurrenciesUseCase()
        // Rates are "units of currency per 1 default-currency unit": 100 USD = 50 EUR.
        mockGetCurrencies.currencies = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1.0),
            Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
        ]
        mockUserDefaults = MockUserDefaultsStorage()
        mockSaveGroup = MockSaveGroupTransactionUseCase()
        walletCards = FakeWalletCardStore()

        mockObserveAccounts.send([
            Account(
                id: "account-1",
                name: "USD Account",
                type: .cash,
                currencyCode: "USD",
                icon: "dollarsign.circle",
                color: "#FF0000"
            ),
            Account(
                id: "account-2",
                name: "EUR Account",
                type: .cash,
                currencyCode: "EUR",
                icon: "eurosign.circle",
                color: "#00FF00"
            ),
            Account(
                id: "account-3",
                name: "USD Savings",
                type: .cash,
                currencyCode: "USD",
                icon: "banknote",
                color: "#0000FF"
            )
        ])

        mockObserveCategories.send([
            SpendingCategory(
                id: "food",
                name: "Food",
                parentCategoryId: nil,
                icon: "cart"
            ),
            SpendingCategory(
                id: "salary",
                name: "Salary",
                parentCategoryId: nil,
                icon: "briefcase",
                type: .income
            )
        ])

        mockUserDefaults.defaultCurrencyId = "USD"

        let getTransUC = mockGetTransactions!
        let createTransUC = mockCreateTransaction!
        let updateTransUC = mockUpdateTransaction!
        let userDef = mockUserDefaults!

        Container.shared.getTransactionsUseCase.register { getTransUC }
        let drafts = mockDrafts!
        Container.shared.getDraftsUseCase.register { MockGetDraftsUseCase(store: drafts) }
        Container.shared.confirmDraftUseCase.register { MockConfirmDraftUseCase(store: drafts) }
        Container.shared.deleteDraftUseCase.register { MockDeleteDraftUseCase(store: drafts) }
        let merchants = FakeLearnMerchantCategoryUseCase()
        learnMerchantCategory = merchants
        Container.shared.learnMerchantCategoryUseCase.register { merchants }
        Container.shared.createTransactionUseCase.register { createTransUC }
        Container.shared.updateTransactionUseCase.register { updateTransUC }
        Container.shared.userDefaultsStorage.register { userDef }
        let saveGroupUC = mockSaveGroup!
        Container.shared.saveGroupTransactionUseCase.register { saveGroupUC }

        sut = makeSut()
    }

    override func tearDown() {
        Container.shared.reset()
        sut = nil
        mockObserveAccounts = nil
        mockObserveCategories = nil
        mockSaveFavorite = nil
        mockGetTransactions = nil
        mockCreateTransaction = nil
        mockUpdateTransaction = nil
        mockUserDefaults = nil
        mockGetCurrencies = nil
        super.tearDown()
    }

    private func makeSut(
        observeAccountsUseCase: ObserveAccountsUseCase? = nil,
        observeFavoritesUseCase: ObserveFavoritesUseCase? = nil,
        getRecentTagsUseCase: GetRecentTagsUseCase? = nil,
        recordTagUsageUseCase: RecordTagUsageUseCase? = nil,
        getTagsUseCase: GetTagsUseCase? = nil,
        mode: AddTransactionSheetViewModel.Mode = .create()
    ) -> AddTransactionSheetViewModel {
        AddTransactionSheetViewModel(
            deps: MockAddTransactionSheetDeps(
                observeAccountsUseCase: observeAccountsUseCase ?? mockObserveAccounts,
                observeCategoriesUseCase: mockObserveCategories,
                observeFavoritesUseCase: observeFavoritesUseCase ?? MockObserveFavoritesUseCase(),
                saveFavoriteFromTransactionUseCase: mockSaveFavorite,
                getRecentTagsUseCase: getRecentTagsUseCase ?? MockGetRecentTagsUseCase(),
                recordTagUsageUseCase: recordTagUsageUseCase ?? MockRecordTagUsageUseCase(),
                getTagsUseCase: getTagsUseCase ?? MockGetTagsUseCase(),
                getCurrenciesUseCase: mockGetCurrencies,
                saveTransactionWithRepeatUseCase: MockSaveTransactionWithRepeatUseCase(),
                recurringOccurrences: FakeRecurringOccurrencesRunner(),
                walletCardStore: walletCards,
                featureTipEvents: MockFeatureTipEventReporter()
            ),
            mode: mode
        )
    }

    private struct MockAddTransactionSheetDeps: AddTransactionSheetViewModelDeps {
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
        let walletCardStore: any WalletCardStoring
        let featureTipEvents: any FeatureTipEventReporting
    }

    // MARK: - Async Helpers

    private enum TestError: LocalizedError {
        case failed

        var errorDescription: String? { "Test failure" }
    }

    /// Waits until the view model received accounts, categories and finished loading the transaction (if any).
    private func waitUntilLoaded(
        _ viewModel: AddTransactionSheetViewModel,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        await waitUntil(file: file, line: line) { !viewModel.isLoading }
    }

    /// Gives fire-and-forget work a chance to run before asserting it didn't happen.
    private func letPendingTasksRun() async {
        try? await Task.sleep(nanoseconds: 50_000_000)
    }

    // MARK: - State Helpers

    private func fromAmountValue(_ state: AddTransactionSheetViewModel.State) -> String {
        switch state.amountType {
        case .expense(let amount, _), .income(let amount, _): return amount.value
        case .transfer(let from, _, _): return from.value
        }
    }

    private func toAmountValue(_ state: AddTransactionSheetViewModel.State) -> String {
        switch state.amountType {
        case .expense, .income: return ""
        case .transfer(_, let to, _): return to.value
        }
    }

    private func selectedAmountSection(_ state: AddTransactionSheetViewModel.State) -> AmountSection? {
        if case .transfer(_, _, let selected) = state.amountType {
            return selected
        }
        return nil
    }

    private func isTransfer(_ state: AddTransactionSheetViewModel.State) -> Bool {
        if case .transfer = state.amountType { return true }
        return false
    }

    private func fromAccountTitle(_ state: AddTransactionSheetViewModel.State) -> String? {
        switch state.amountType {
        case .expense(let amount, _), .income(let amount, _):
            if case .loaded(_, let title, _) = amount.account { return title }
        case .transfer(let from, _, _):
            if case .loaded(_, let title, _) = from.account { return title }
        }
        return nil
    }

    private func toAccountTitle(_ state: AddTransactionSheetViewModel.State) -> String? {
        switch state.amountType {
        case .expense, .income:
            return nil
        case .transfer(_, let to, _):
            if case .loaded(_, let title, _) = to.account { return title }
        }
        return nil
    }

    private func categoryTitle(_ state: AddTransactionSheetViewModel.State) -> String? {
        switch state.amountType {
        case .expense(_, let category), .income(_, let category):
            if case .loaded(_, let title, _) = category { return title }
        case .transfer:
            break
        }
        return nil
    }

    private func selectedTags(_ state: AddTransactionSheetViewModel.State) -> [String] {
        state.tags.filter(\.isSelected).map(\.value)
    }

    // MARK: - Initial State Tests

    func testInitialState() async {
        await waitUntilLoaded(sut)

        XCTAssertEqual(sut.currentTransactionType, .expense)
        XCTAssertEqual(fromAmountValue(sut.state), "")
        XCTAssertEqual(fromAccountTitle(sut.state), "USD Account")
        XCTAssertFalse(sut.state.isValid)
        XCTAssertNil(sut.state.error)
    }

    func testInitialState_UsesLastUsedAccount() async {
        mockUserDefaults.lastUsedAccountId = "account-2"

        let viewModel = makeSut()
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
    }

    func testInitialState_DeletedLastUsedAccount_FallsBackToFirstAccount() async {
        mockUserDefaults.lastUsedAccountId = "deleted-account"

        let viewModel = makeSut()
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "USD Account")
    }

    // MARK: - Prefill Tests

    func testPrefill_AppliesAllFields() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-1",
                toAccountId: "account-2",
                categoryId: "food",
                type: .transfer,
                notes: "Note",
                fromAmount: 10,
                toAmount: 5,
                date: Date(timeIntervalSince1970: 0),
                tags: ["work", "food"]
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.currentTransactionType, .transfer)
        XCTAssertEqual(fromAmountValue(viewModel.state), "10")
        XCTAssertEqual(toAmountValue(viewModel.state), "5")
        XCTAssertEqual(fromAccountTitle(viewModel.state), "USD Account")
        XCTAssertEqual(toAccountTitle(viewModel.state), "EUR Account")
        XCTAssertEqual(viewModel.state.notes, "Note")
        XCTAssertEqual(viewModel.state.dateValue, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(selectedTags(viewModel.state), ["food", "work"])
    }

    func testPrefill_FromVoice_ExposesFilledFields() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-1",
                notes: "Coffee 5",
                fromAmount: 5,
                source: .voice(filled: [.amount, .note])
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.voiceFilledFields, [.amount, .note])
        XCTAssertEqual(viewModel.createEntryMethod, .voice)
    }

    func testPrefill_NotFromVoice_HasNoFilledFields() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(fromAccountId: "account-1", fromAmount: 5))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertTrue(viewModel.voiceFilledFields.isEmpty)
        XCTAssertEqual(viewModel.createEntryMethod, .manual)
    }

    func testPrefill_NormalizesTags() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(fromAccountId: "account-1", tags: [" Trip ", "TRIP", "Kids"]))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.tags, ["kids", "trip"])
    }

    func testPrefill_FromVoice_ShowsCents() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-1",
                fromAmount: 4.5,
                source: .voice(filled: [.amount])
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAmountValue(viewModel.state), "4.50")
    }

    func testPrefill_FromVoice_WholeAndFullAmountsAreLeftAlone() async {
        for (amount, expected): (Amount, String) in [(5, "5"), (12.25, "12.25")] {
            let viewModel = makeSut(
                mode: .create(prefill: AddTransactionPrefill(
                    fromAccountId: "account-1",
                    fromAmount: amount,
                    source: .voice(filled: [.amount])
                ))
            )
            await waitUntilLoaded(viewModel)

            XCTAssertEqual(fromAmountValue(viewModel.state), expected)
        }
    }

    func testPrefill_NotFromVoice_KeepsAmountAsTyped() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(fromAccountId: "account-1", fromAmount: 4.5))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAmountValue(viewModel.state), "4.5")
    }

    func testSave_FromVoice_TracksVoiceEntry() async {
        let methods = await savedEntryMethods(source: .voice(filled: [.amount]))

        XCTAssertEqual(methods, ["voice"])
    }

    func testSave_NotFromVoice_TracksManualEntry() async {
        let methods = await savedEntryMethods(source: .standard)

        XCTAssertEqual(methods, ["manual"])
    }

    func testPrefill_NilFromAccountId_FallsBackToDefaultAccount() async {
        mockUserDefaults.defaultAccountId = "account-2"
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                type: .expense,
                fromAmount: 5
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
    }

    func testPrefill_DeletedAccountId_FallsBackToExistingAccount() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "deleted-account",
                type: .expense,
                fromAmount: 5
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "USD Account")
    }

    func testPrefill_Income_UsesToAccountId() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                toAccountId: "account-2",
                type: .income,
                fromAmount: 5
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
    }

    func testPrefill_Income_FallsBackToFromAccountId() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-2",
                type: .income,
                fromAmount: 5
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
    }

    /// A Home or Favorites tap: the favorite's fields, no name and the star off (ADR 0066).
    func testPrefill_FromFavorite_FillsFieldsWithoutDescriptionAndStarOff() async {
        let favorite = Favorite(
            id: "fav-lunch",
            type: .expense,
            amount: 12,
            accountId: "account-2",
            categoryId: "food",
            description: "Lunch",
            tags: ["work"]
        )
        let viewModel = makeSut(mode: .create(prefill: AddTransactionPrefill(favorite: favorite)))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.currentTransactionType, .expense)
        XCTAssertEqual(fromAmountValue(viewModel.state), "12")
        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
        XCTAssertEqual(categoryTitle(viewModel.state), "Food")
        XCTAssertEqual(selectedTags(viewModel.state), ["work"])
        XCTAssertEqual(viewModel.description, "")
        XCTAssertEqual(viewModel.favoriteSelection, .none)
        XCTAssertFalse(viewModel.state.isFavorite)
    }

    func testFavoriteSelectionSheet_ReceivesCurrentSelection() async {
        await waitUntilLoaded(sut)
        sut.useName("Late night pizza")

        let sheetViewModel = sut.makeFavoriteSelectionSheetViewModel()

        XCTAssertEqual(sheetViewModel.selection, .newName("Late night pizza"))
    }

    // MARK: - Amount Keyboard Tests

    func testPressKey_AppendsDigitsToSelectedSection() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("5")
        sut.selectAmountSection(.to)
        XCTAssertEqual(toAmountValue(sut.state), "2.5")
        sut.pressKey(.delete)
        sut.pressKey(.delete)
        sut.pressKey(.delete)
        sut.pressKey(.digit(8))
        sut.pressKey(.digit(5))

        XCTAssertEqual(toAmountValue(sut.state), "85")
        XCTAssertEqual(fromAmountValue(sut.state), "5")
    }

    func testPressKey_DeleteRemovesLastCharacter() async {
        await waitUntilLoaded(sut)

        sut.setFromAmount("123")
        sut.pressKey(.delete)

        XCTAssertEqual(fromAmountValue(sut.state), "12")
    }

    func testPressKey_DecimalAddedOnceOnly() async {
        await waitUntilLoaded(sut)

        sut.setFromAmount("12")
        sut.pressKey(.decimalSeparator)
        sut.pressKey(.digit(5))
        sut.pressKey(.decimalSeparator)

        XCTAssertEqual(fromAmountValue(sut.state), "12.5")
    }

    func testPressKey_LeadingZeroAfterDeleteDoesNotStack() async {
        await waitUntilLoaded(sut)

        sut.pressKey(.decimalSeparator)
        sut.pressKey(.delete)
        sut.pressKey(.digit(2))
        sut.pressKey(.digit(0))
        sut.pressKey(.digit(0))

        XCTAssertEqual(fromAmountValue(sut.state), "200")
    }

    func testPressKey_ZeroDigitReplacesLeadingZero() async {
        await waitUntilLoaded(sut)

        sut.setFromAmount("0")
        sut.pressKey(.digit(7))

        XCTAssertEqual(fromAmountValue(sut.state), "7")
    }

    func testSelectAmountSection_RoundsPreviouslyEditedSection() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("100.12345")
        sut.setToAmount("200")
        sut.selectAmountSection(.to)

        XCTAssertEqual(selectedAmountSection(sut.state), .to)
        XCTAssertEqual(fromAmountValue(sut.state), "100.12")
    }

    func testSelectAmountSection_DoesNotPadDeselectedAmount() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.pressKey(.digit(5))
        sut.selectAmountSection(.to)

        XCTAssertEqual(fromAmountValue(sut.state), "5")

        sut.selectAmountSection(.from)
        sut.pressKey(.digit(7))

        XCTAssertEqual(fromAmountValue(sut.state), "57")
    }

    func testSelectAmountSection_KeepsTypedDecimalsAndDropsDanglingSeparator() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("12.50")
        sut.selectAmountSection(.to)
        XCTAssertEqual(fromAmountValue(sut.state), "12.50")

        sut.setToAmount("8.")
        sut.selectAmountSection(.from)
        XCTAssertEqual(toAmountValue(sut.state), "8")
    }

    func testTransfer_KeyboardKeepsSelectedSectionAcrossAccountChanges() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.selectAmountSection(.to)

        sut.setToAccountId(accountId: "account-3")

        XCTAssertEqual(selectedAmountSection(sut.state), .to)
    }

    func testTransfer_AlwaysShowsBothSections() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")

        XCTAssertTrue(isTransfer(sut.state), "Same-currency transfers show both sections too")
        XCTAssertEqual(selectedAmountSection(sut.state), .from)
        XCTAssertEqual(toAccountTitle(sut.state), "USD Savings")
    }

    // MARK: - Transfer Auto-calculation Tests

    func testTransfer_SameCurrency_ToFollowsFrom() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.pressKey(.digit(4))
        XCTAssertEqual(toAmountValue(sut.state), "4")
        sut.pressKey(.digit(0))

        XCTAssertEqual(toAmountValue(sut.state), "40")
    }

    func testTransfer_CrossCurrency_ToIsConvertedFromFrom() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("100")

        XCTAssertEqual(toAmountValue(sut.state), "50")
    }

    func testTransfer_EditingTo_KeepsFrom_AndLaterFromEditRecalculatesTo() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("100")
        sut.selectAmountSection(.to)
        sut.pressKey(.delete)
        sut.pressKey(.delete)
        sut.pressKey(.digit(4))
        sut.pressKey(.digit(5))

        XCTAssertEqual(toAmountValue(sut.state), "45")
        XCTAssertEqual(fromAmountValue(sut.state), "100")

        sut.selectAmountSection(.from)
        sut.pressKey(.digit(0))

        XCTAssertEqual(fromAmountValue(sut.state), "1000")
        XCTAssertEqual(toAmountValue(sut.state), "500")
    }

    func testTransfer_TypingIntoDerivedTo_ReplacesIt() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.pressKey(.digit(1))
        sut.pressKey(.digit(0))
        sut.pressKey(.digit(0))
        sut.pressKey(.digit(0))
        XCTAssertEqual(toAmountValue(sut.state), "1000")

        sut.selectAmountSection(.to)
        sut.pressKey(.digit(1))
        XCTAssertEqual(toAmountValue(sut.state), "1", "The first digit replaces the derived amount")
        sut.pressKey(.digit(5))
        XCTAssertEqual(toAmountValue(sut.state), "15", "Later digits append")
        XCTAssertEqual(fromAmountValue(sut.state), "1000")
    }

    func testTransfer_SeparatorIntoDerivedTo_ReplacesIt() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("20")
        sut.selectAmountSection(.to)
        sut.pressKey(.decimalSeparator)

        XCTAssertEqual(toAmountValue(sut.state), "0.")
    }

    func testTransfer_DeleteOnDerivedTo_EditsIt() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("250")
        sut.selectAmountSection(.to)
        sut.pressKey(.delete)

        XCTAssertEqual(toAmountValue(sut.state), "25")
    }

    func testTransfer_ToBecomesDerivedAgainAfterFromEdit_AndReplacesAgain() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("100")
        sut.selectAmountSection(.to)
        sut.pressKey(.digit(9))
        XCTAssertEqual(toAmountValue(sut.state), "9")
        sut.pressKey(.digit(9))
        XCTAssertEqual(toAmountValue(sut.state), "99", "A hand-typed amount is edited in place")

        sut.selectAmountSection(.from)
        sut.pressKey(.digit(0))
        XCTAssertEqual(toAmountValue(sut.state), "1000")

        sut.selectAmountSection(.to)
        sut.pressKey(.digit(7))
        XCTAssertEqual(toAmountValue(sut.state), "7")
    }

    func testTransfer_StoredToAmount_IsEditedInPlace() async {
        seedTransaction(
            type: .transfer,
            fromAmount: 100,
            toAmount: 90,
            fromAccountId: "account-1",
            toAccountId: "account-2",
            categoryId: nil
        )
        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        viewModel.selectAmountSection(.to)
        viewModel.pressKey(.digit(5))

        XCTAssertEqual(toAmountValue(viewModel.state), "905", "A saved amount is not a suggestion")
    }

    func testTransfer_ChangingToAccount_RecalculatesTo() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("100")
        XCTAssertEqual(toAmountValue(sut.state), "100")

        sut.setToAccountId(accountId: "account-2")

        XCTAssertEqual(toAmountValue(sut.state), "50")
    }

    func testSwitchingExpenseToTransfer_DerivesToFromEnteredAmount() async {
        await waitUntilLoaded(sut)

        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("30")
        sut.setType(.transfer)

        XCTAssertEqual(fromAmountValue(sut.state), "30")
        XCTAssertEqual(toAmountValue(sut.state), "15")
    }

    func testSwitchingIncomeToTransfer_SameCurrency_CopiesEnteredAmount() async {
        await waitUntilLoaded(sut)

        sut.setType(.income)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("30")
        sut.setType(.transfer)

        XCTAssertEqual(toAmountValue(sut.state), "30")
    }

    func testTransfer_MissingRate_FallsBackToOneToOne() async {
        mockGetCurrencies.currencies = [
            Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1.0)
        ]
        let viewModel = makeSut()
        await waitUntilLoaded(viewModel)

        viewModel.setType(.transfer)
        viewModel.setFromAccountId(accountId: "account-1")
        viewModel.setToAccountId(accountId: "account-2")
        viewModel.setFromAmount("100")

        XCTAssertEqual(toAmountValue(viewModel.state), "100")
    }

    func testPrefill_TransferWithoutToAmount_DerivesToOnceRatesLoad() async {
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-1",
                toAccountId: "account-2",
                type: .transfer,
                fromAmount: 100
            ))
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(toAmountValue(viewModel.state), "50")
    }

    // MARK: - Type Switching Tests

    func testSwitchingToTransfer_ClearsCategory() async {
        await waitUntilLoaded(sut)

        sut.setCategory(categoryId: "food")
        XCTAssertEqual(categoryTitle(sut.state), "Food")

        sut.setType(.transfer)
        sut.setType(.expense)

        XCTAssertNil(categoryTitle(sut.state))
    }

    func testSwitchingToIncome_ClearsExpenseCategory() async {
        await waitUntilLoaded(sut)

        sut.setCategory(categoryId: "food")
        sut.setType(.income)

        XCTAssertNil(categoryTitle(sut.state))
    }

    func testSwitchingToExpense_ClearsIncomeCategory() async {
        await waitUntilLoaded(sut)

        sut.setType(.income)
        sut.setCategory(categoryId: "salary")
        sut.setType(.expense)

        XCTAssertNil(categoryTitle(sut.state))
    }

    // MARK: - Save Tests

    func testSave_Expense_SavesFormFields() async throws {
        await waitUntilLoaded(sut)

        sut.setFromAmount("12.5")
        sut.setFromAccountId(accountId: "account-2")
        sut.setCategory(categoryId: "food")
        sut.setNotes("With team")
        sut.setTags(["work", "food"])

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockUpdateTransaction.updatedTransactions.isEmpty)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.type, .expense)
        XCTAssertEqual(transaction.fromAmount, 12.5)
        XCTAssertEqual(transaction.toAmount, 0)
        XCTAssertEqual(transaction.fromAccountId, "account-2")
        XCTAssertEqual(transaction.toAccountId, "")
        XCTAssertEqual(transaction.categoryId, "food")
        XCTAssertNil(transaction.description)
        XCTAssertEqual(transaction.notes, "With team")
        XCTAssertEqual(transaction.tags, ["food", "work"])
        XCTAssertFalse(transaction.isDraft)
    }

    func testSave_Income_StoresAmountAndAccountInToFields() async throws {
        await waitUntilLoaded(sut)

        sut.setType(.income)
        sut.setFromAmount("50")
        sut.setFromAccountId(accountId: "account-2")
        sut.setCategory(categoryId: "salary")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.type, .income)
        XCTAssertEqual(transaction.fromAmount, 0)
        XCTAssertEqual(transaction.toAmount, 50)
        XCTAssertEqual(transaction.fromAccountId, "")
        XCTAssertEqual(transaction.toAccountId, "account-2")
        XCTAssertEqual(transaction.categoryId, "salary")
    }

    func testSave_Transfer_CrossCurrency_SavesBothAmounts() async throws {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")
        sut.setFromAmount("100")
        sut.setToAmount("90")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.type, .transfer)
        XCTAssertEqual(transaction.fromAmount, 100)
        XCTAssertEqual(transaction.toAmount, 90)
        XCTAssertEqual(transaction.fromAccountId, "account-1")
        XCTAssertEqual(transaction.toAccountId, "account-2")
        XCTAssertNil(transaction.categoryId)
    }

    func testSave_Transfer_SameCurrency_UsesFromAmountForBothSides() async throws {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.fromAmount, 40)
        XCTAssertEqual(transaction.toAmount, 40)
        XCTAssertEqual(transaction.toAccountId, "account-3")
    }

    func testSave_SameCurrencyTransfer_ClearedToAmount_FallsBackToFromAmount() async throws {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        sut.setFromAmount("100")
        sut.setToAmount("")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.fromAmount, 100)
        XCTAssertEqual(transaction.toAmount, 100)
    }

    func testSave_UpdatesLastUsedAccount() async {
        await waitUntilLoaded(sut)

        sut.setFromAmount("10")
        sut.setFromAccountId(accountId: "account-2")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(mockUserDefaults.lastUsedAccountId, "account-2")
    }

    func testSaveTransaction_ClearsPendingName() async {
        await waitUntilLoaded(sut)

        sut.useName("Pending name")
        sut.setFromAmount("10")
        sut.setFromAccountId(accountId: "account-1")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(sut.favoriteSelection, .none)
    }

    // MARK: - Save Error Tests

    func testSave_InvalidForm_ReturnsFalseAndShowsError() async {
        await waitUntilLoaded(sut)

        let success = await sut.saveTransaction()

        XCTAssertFalse(success)
        XCTAssertTrue(mockCreateTransaction.createdTransactions.isEmpty)
        XCTAssertNotNil(sut.state.error)
    }

    func testSave_CreateFails_ReturnsFalseAndSkipsSideEffects() async {
        let recordUC = MockRecordTagUsageUseCase()
        let viewModel = makeSut(recordTagUsageUseCase: recordUC)
        await waitUntilLoaded(viewModel)
        mockCreateTransaction.error = TestError.failed

        viewModel.setFromAmount("10")
        viewModel.useName("Coffee")
        viewModel.setTags(["coffee"])

        let success = await viewModel.saveTransaction()
        await letPendingTasksRun()

        XCTAssertFalse(success)
        XCTAssertEqual(viewModel.state.error, "Test failure")
        XCTAssertTrue(viewModel.state.isValid, "Saving state must be reset so the user can retry")
        XCTAssertTrue(recordUC.recorded.isEmpty)
        XCTAssertTrue(mockSaveFavorite.calls.isEmpty, "No favorite is saved without its transaction")
        XCTAssertNil(mockUserDefaults.lastUsedAccountId)
    }

    func testDismissError_ClearsError() async {
        await waitUntilLoaded(sut)
        _ = await sut.saveTransaction()
        XCTAssertNotNil(sut.state.error)

        sut.dismissError()

        XCTAssertNil(sut.state.error)
    }

    // MARK: - Edit & Copy Tests

    private func seedTransaction(
        type: TransactionType = .expense,
        fromAmount: Amount = 20,
        toAmount: Amount = 0,
        fromAccountId: String = "account-1",
        toAccountId: String = "",
        categoryId: String? = "food",
        isDraft: Bool = false
    ) {
        mockGetTransactions.transactionsToReturn = [
            Transaction(
                id: "tx-1",
                type: type,
                fromAmount: fromAmount,
                toAmount: toAmount,
                fromAccountId: fromAccountId,
                toAccountId: toAccountId,
                categoryId: categoryId,
                description: "Original",
                notes: "Original notes",
                date: Date(timeIntervalSince1970: 0),
                tags: ["work", "bonus"],
                isDraft: isDraft
            )
        ]
    }

    func testEdit_LoadsIncomeTransactionIntoForm() async {
        seedTransaction(
            type: .income,
            fromAmount: 0,
            toAmount: 250,
            fromAccountId: "",
            toAccountId: "account-2",
            categoryId: "salary",
            isDraft: true
        )

        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.currentTransactionType, .income)
        XCTAssertEqual(fromAmountValue(viewModel.state), "250")
        XCTAssertEqual(fromAccountTitle(viewModel.state), "EUR Account")
        XCTAssertEqual(categoryTitle(viewModel.state), "Salary")
        XCTAssertEqual(viewModel.description, "Original")
        XCTAssertFalse(viewModel.state.isFavorite, "An edited transaction isn't matched back to a favorite")
        XCTAssertEqual(viewModel.state.notes, "Original notes")
        XCTAssertEqual(viewModel.state.dateValue, Date(timeIntervalSince1970: 0))
        XCTAssertEqual(selectedTags(viewModel.state), ["bonus", "work"])
    }

    func testEdit_LoadsTransferTransactionIntoForm() async {
        seedTransaction(
            type: .transfer,
            fromAmount: 100,
            toAmount: 90,
            fromAccountId: "account-1",
            toAccountId: "account-2",
            categoryId: nil
        )

        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.currentTransactionType, .transfer)
        XCTAssertEqual(fromAmountValue(viewModel.state), "100")
        XCTAssertEqual(toAmountValue(viewModel.state), "90")
        XCTAssertEqual(fromAccountTitle(viewModel.state), "USD Account")
        XCTAssertEqual(toAccountTitle(viewModel.state), "EUR Account")
    }

    func testEdit_Draft_SavesAsRealTransaction() async throws {
        seedTransaction(isDraft: true)

        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockUpdateTransaction.updatedTransactions.first)
        XCTAssertFalse(transaction.isDraft, "Manual entry never saves drafts")
    }

    func testEditDraft_LoadsTheLocalDraft_AndSavingConfirmsIt() async throws {
        mockDrafts.drafts = [
            Transaction(
                id: "draft-1",
                type: .expense,
                fromAmount: 12,
                fromAccountId: "account-1",
                categoryId: "food",
                notes: "Siri: 12 on food",
                isDraft: true
            )
        ]

        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        XCTAssertEqual(fromAmountValue(viewModel.state), "12")
        XCTAssertEqual(viewModel.state.notes, "Siri: 12 on food")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockUpdateTransaction.updatedTransactions.isEmpty)
        XCTAssertTrue(mockCreateTransaction.createdTransactions.isEmpty, "confirming goes through the draft use case")
        let confirmed = try XCTUnwrap(mockDrafts.confirmed.first)
        XCTAssertEqual(confirmed.id, "draft-1")
        XCTAssertFalse(confirmed.isDraft)
        XCTAssertEqual(confirmed.fromAmount, 12)
    }

    // MARK: - Apple Pay card account

    func testApplePayDraft_ConfirmedWithAnotherAccount_AsksAboutTheCard() async throws {
        mockUserDefaults.defaultAccountId = "account-1"
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.walletCards = ["draft-1": "DebitMastercard"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setFromAccountId(accountId: "account-2")

        let saved = await viewModel.saveTransaction()

        XCTAssertTrue(saved)
        let prompt = try XCTUnwrap(viewModel.cardAccountPromptAfterSave())
        XCTAssertEqual(prompt.cardName, "DebitMastercard")
        XCTAssertEqual(prompt.accountId, "account-2")
        XCTAssertEqual(prompt.accountName, "EUR Account")
        XCTAssertNil(walletCards.assignments["DebitMastercard"], "nothing changes before the answer")

        viewModel.useAccountForCard(prompt)

        XCTAssertEqual(walletCards.assignments["DebitMastercard"], "account-2")
    }

    func testApplePayDraft_ConfirmedWithTheCardsAccount_DoesntAsk() async {
        walletCards.assignments = ["DebitMastercard": "account-2"]
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-2", isDraft: true)
        ]
        mockDrafts.walletCards = ["draft-1": "DebitMastercard"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()

        XCTAssertNil(viewModel.cardAccountPromptAfterSave())
    }

    func testApplePayDraft_UnassignedCard_ComparesWithTheDefaultAccount() async {
        mockUserDefaults.defaultAccountId = "account-1"
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.walletCards = ["draft-1": "Visa"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()

        XCTAssertNil(viewModel.cardAccountPromptAfterSave())
    }

    func testSiriDraft_NeverAsksAboutACard() async {
        mockUserDefaults.defaultAccountId = "account-1"
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-1", isDraft: true)
        ]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setFromAccountId(accountId: "account-2")

        _ = await viewModel.saveTransaction()

        XCTAssertNil(viewModel.cardAccountPromptAfterSave())
    }

    // MARK: - Apple Pay merchant category

    func testApplePayDraft_MerchantWithoutACategory_AsksAndRemembersOnAlwaysUse() async throws {
        mockDrafts.drafts = [applePayDraft()]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setCategory(categoryId: "food")

        _ = await viewModel.saveTransaction()
        let asked = await viewModel.merchantCategoryPromptAfterSave()
        let prompt = try XCTUnwrap(asked)

        XCTAssertEqual(prompt.merchant, "Lidl")
        XCTAssertEqual(prompt.categoryName, "Food")
        XCTAssertNil(prompt.currentCategoryName)
        XCTAssertTrue(learnMerchantCategory.remembered.isEmpty, "nothing is learned before the answer")

        await viewModel.rememberCategoryForMerchant(prompt)

        XCTAssertEqual(learnMerchantCategory.remembered.map(\.categoryId), ["food"])
        XCTAssertEqual(learnMerchantCategory.remembered.first?.merchant, "Lidl")
    }

    func testApplePayDraft_OtherCategoryThanTheMerchants_AsksWithTheCurrentOne() async throws {
        mockDrafts.drafts = [applePayDraft()]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.current = ["Lidl": "transport"]
        mockObserveCategories.send([
            SpendingCategory(id: "food", name: "Food"),
            SpendingCategory(id: "transport", name: "Transport")
        ])
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setCategory(categoryId: "food")

        _ = await viewModel.saveTransaction()
        let asked = await viewModel.merchantCategoryPromptAfterSave()
        let prompt = try XCTUnwrap(asked)

        XCTAssertEqual(prompt.categoryName, "Food")
        XCTAssertEqual(prompt.currentCategoryName, "Transport")
    }

    func testApplePayDraft_TheMerchantsOwnCategory_DoesntAsk() async {
        mockDrafts.drafts = [applePayDraft(category: "food")]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.current = ["Lidl": "food"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()
        let prompt = await viewModel.merchantCategoryPromptAfterSave()

        XCTAssertNil(prompt)
    }

    func testApplePayDraft_WithoutACategoryOrAsIncome_DoesntAsk() async {
        mockDrafts.drafts = [applePayDraft()]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()
        let withoutCategory = await viewModel.merchantCategoryPromptAfterSave()
        viewModel.setType(.income)
        viewModel.setCategory(categoryId: "salary")
        let asIncome = await viewModel.merchantCategoryPromptAfterSave()

        XCTAssertNil(withoutCategory)
        XCTAssertNil(asIncome)
    }

    func testSiriDraft_NeverAsksAboutAMerchant() async {
        mockDrafts.drafts = [applePayDraft(category: "food")]
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()
        let prompt = await viewModel.merchantCategoryPromptAfterSave()

        XCTAssertNil(prompt)
    }

    func testApplePayDraft_LookupFails_DoesntAsk_AndTracksTheRead() async {
        let errors = registerErrorRecorder()
        mockDrafts.drafts = [applePayDraft(category: "food")]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.proposalError = NSError(domain: "store", code: 1)
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()
        let prompt = await viewModel.merchantCategoryPromptAfterSave()

        XCTAssertNil(prompt)
        XCTAssertEqual(errors.metadata, [["layer": "presentation", "entity_type": "merchant_category", "operation": "read"]])
    }

    func testApplePayDraft_LookupCancelled_DoesntAsk_AndTracksNothing() async {
        let errors = registerErrorRecorder()
        mockDrafts.drafts = [applePayDraft(category: "food")]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.proposalError = CancellationError()
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)

        _ = await viewModel.saveTransaction()
        let prompt = await viewModel.merchantCategoryPromptAfterSave()

        XCTAssertNil(prompt)
        XCTAssertTrue(errors.metadata.isEmpty)
    }

    func testApplePayDraft_AlwaysUseFails_TracksTheWrite_AndTheTransactionStaysSaved() async throws {
        let errors = registerErrorRecorder()
        mockDrafts.drafts = [applePayDraft()]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.rememberError = NSError(domain: "document", code: 1)
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setCategory(categoryId: "food")
        let saved = await viewModel.saveTransaction()
        let asked = await viewModel.merchantCategoryPromptAfterSave()
        let prompt = try XCTUnwrap(asked)

        await viewModel.rememberCategoryForMerchant(prompt)

        XCTAssertTrue(saved)
        XCTAssertEqual(mockDrafts.confirmed.map(\.id), ["draft-1"])
        XCTAssertTrue(learnMerchantCategory.remembered.isEmpty)
        XCTAssertEqual(errors.metadata, [["layer": "presentation", "entity_type": "merchant_category", "operation": "write"]])
    }

    func testApplePayDraft_AlwaysUseCancelled_TracksNothing() async throws {
        let errors = registerErrorRecorder()
        mockDrafts.drafts = [applePayDraft()]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        learnMerchantCategory.rememberError = CancellationError()
        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setCategory(categoryId: "food")
        _ = await viewModel.saveTransaction()
        let asked = await viewModel.merchantCategoryPromptAfterSave()
        let prompt = try XCTUnwrap(asked)

        await viewModel.rememberCategoryForMerchant(prompt)

        XCTAssertTrue(errors.metadata.isEmpty)
    }

    /// A split has several categories: confirming an Apple Pay draft as one never asks.
    func testApplePayDraft_SavedAsASplit_DoesntAsk() async {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", categoryId: "food", isDraft: true)
        ]
        mockDrafts.walletMerchants = ["draft-1": "Lidl"]
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let saved = await sut.saveTransaction()
        let prompt = await sut.merchantCategoryPromptAfterSave()

        XCTAssertTrue(saved)
        XCTAssertNil(prompt)
        XCTAssertTrue(learnMerchantCategory.remembered.isEmpty)
    }

    func testEditDraft_SavedDaysLater_KeepsTheDraftsDate() async throws {
        let created = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -3, to: Date()))
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-1", date: created, isDraft: true)
        ]

        let viewModel = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(viewModel)
        _ = await viewModel.saveTransaction()

        XCTAssertEqual(mockDrafts.confirmed.first?.date, created)
    }

    func testEditDraft_DraftNoLongerExists_ClosesInsteadOfOpeningAnEmptyForm() async {
        mockDrafts.drafts = []

        let viewModel = makeSut(mode: .editDraft(draftId: "gone"))
        await waitUntilLoaded(viewModel)

        XCTAssertTrue(viewModel.didFailToLoad)
        let success = await viewModel.saveTransaction()
        XCTAssertFalse(success)
        XCTAssertTrue(mockDrafts.confirmed.isEmpty)
        XCTAssertTrue(mockCreateTransaction.createdTransactions.isEmpty)
    }

    func testEditDraft_SplitSave_SavesTheSplitAndDeletesTheDraft() async throws {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", isDraft: true)
        ]
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(mockSaveGroup.calls.count, 1)
        XCTAssertEqual(mockSaveGroup.calls.first?.parts.first?.id, "draft-1", "the first part keeps the draft's (occurrence) id")
        XCTAssertNotEqual(mockSaveGroup.calls.first?.groupId, "draft-1", "the split gets a group id of its own")
        XCTAssertEqual(mockDrafts.deletedConfirmedIds, ["draft-1"], "removed as confirmed, not skipped")
        XCTAssertTrue(mockDrafts.deletedIds.isEmpty)
        XCTAssertTrue(mockDrafts.confirmed.isEmpty)
    }

    func testEditDraft_SplitSave_DraftIdDeletedBefore_SavesUnderTheReplacementId() async throws {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.replacementIds = ["draft-1": "fresh-1"]
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(mockSaveGroup.calls.first?.parts.first?.id, "fresh-1", "a deleted id would be refused by the document")
        XCTAssertEqual(mockSaveGroup.calls.first?.parts.count, 2)
        XCTAssertEqual(mockDrafts.deletedConfirmedIds, ["draft-1"])
        XCTAssertEqual(mockDrafts.recordedConfirmations.map(\.draftId), ["draft-1"], "the day is skipped after the save")
        XCTAssertEqual(mockDrafts.recordedConfirmations.map(\.transactionId), ["fresh-1"])
    }

    func testEditDraft_SplitSave_GroupSaveFails_RecordsNoConfirmation_AndKeepsTheDraft() async throws {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.replacementIds = ["draft-1": "fresh-1"]
        mockSaveGroup.error = TestError.failed
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertFalse(success)
        XCTAssertTrue(mockDrafts.recordedConfirmations.isEmpty, "no skip before the split is saved")
        XCTAssertTrue(mockDrafts.deletedConfirmedIds.isEmpty)
        XCTAssertEqual(mockDrafts.drafts.map(\.id), ["draft-1"])
    }

    func testEditDraft_SplitSave_IdCheckFails_SavesNothing_AndKeepsTheDraft() async throws {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.transactionIdError = TestError.failed
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertFalse(success)
        XCTAssertTrue(mockSaveGroup.calls.isEmpty)
        XCTAssertTrue(mockDrafts.deletedConfirmedIds.isEmpty)
        XCTAssertNotNil(sut.error)
    }

    func testEditDraft_SplitSave_DraftDeleteFails_StillReportsSaved() async throws {
        mockDrafts.drafts = [
            Transaction(id: "draft-1", type: .expense, fromAmount: 100, fromAccountId: "account-1", isDraft: true)
        ]
        mockDrafts.deleteError = TestError.failed
        sut = makeSut(mode: .editDraft(draftId: "draft-1"))
        await waitUntilLoaded(sut)
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success, "the split is saved; a retry would save it twice")
        XCTAssertEqual(mockSaveGroup.calls.count, 1)
    }

    func testEdit_Save_UpdatesExistingTransaction() async throws {
        seedTransaction()

        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setFromAmount("25")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockCreateTransaction.createdTransactions.isEmpty)
        let transaction = try XCTUnwrap(mockUpdateTransaction.updatedTransactions.first)
        XCTAssertEqual(transaction.id, "tx-1")
        XCTAssertEqual(transaction.fromAmount, 25)
        XCTAssertEqual(transaction.fromAccountId, "account-1")
        XCTAssertEqual(transaction.categoryId, "food")
        XCTAssertEqual(transaction.description, "Original", "An edit saves the stored description back unchanged")
    }

    func testCopy_Save_CreatesNewTransaction() async throws {
        seedTransaction(isDraft: true)

        let viewModel = makeSut(mode: .copy(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockUpdateTransaction.updatedTransactions.isEmpty)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertNotEqual(transaction.id, "tx-1")
        XCTAssertEqual(transaction.fromAmount, 20)
        XCTAssertNil(transaction.description, "A copy is a new transaction: no description (ADR 0066)")
        XCTAssertFalse(viewModel.state.isFavorite)
    }

    func testEdit_LoadFails_ClosesWithToast_AndBlocksSave() async {
        mockGetTransactions.error = TestError.failed

        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.state.loadFailureMessage, Strings.Common.transactionOpenFailed)
        XCTAssertNil(viewModel.state.error, "Shown as a toast after closing, not as an alert")
        XCTAssertFalse(viewModel.state.isValid)
        let saved = await viewModel.saveTransaction()
        XCTAssertFalse(saved)
        XCTAssertTrue(mockUpdateTransaction.updatedTransactions.isEmpty)
    }

    // MARK: - Favorite Save Tests

    func testSave_WithoutStarSelection_SavesNoFavorite() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("4.5")
        sut.setCategory(categoryId: "food")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockSaveFavorite.calls.isEmpty)
    }

    /// A favorite without an amount, tapped on Home and saved with one, isn't written to.
    func testSave_FromFavoritePrefill_SavesNoFavoriteAndNoDescription() async throws {
        let favorite = Favorite(id: "fav-groceries", type: .expense, accountId: "account-1", categoryId: "food", description: "Groceries")
        let viewModel = makeSut(mode: .create(prefill: AddTransactionPrefill(favorite: favorite)))
        await waitUntilLoaded(viewModel)
        viewModel.setFromAmount("10")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        let transaction = try XCTUnwrap(mockCreateTransaction.createdTransactions.first)
        XCTAssertEqual(transaction.fromAmount, 10)
        XCTAssertNil(transaction.description)
        XCTAssertTrue(mockSaveFavorite.calls.isEmpty)
    }

    func testSave_WithPickedFavorite_SavesThatFavoriteById() async throws {
        await waitUntilLoaded(sut)
        let favorite = Favorite(id: "fav-coffee", type: .expense, accountId: "account-1", categoryId: "food", description: "Coffee")
        sut.applyFavorite(favorite)
        sut.setFromAmount("4.5")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveFavorite.calls.first)
        XCTAssertEqual(call.target, .existing(id: "fav-coffee"))
        XCTAssertEqual(call.transaction.fromAmount, 4.5)
        XCTAssertEqual(call.transaction.categoryId, "food")
        XCTAssertNil(call.transaction.description)
        XCTAssertNil(mockCreateTransaction.createdTransactions.first?.description)
        XCTAssertEqual(sut.favoriteSelection, .none)
    }

    func testSave_WithNewName_CreatesFavoriteWithThatName() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("12")
        sut.setCategory(categoryId: "food")
        sut.useName("Taxi")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveFavorite.calls.first)
        XCTAssertEqual(call.target, .new(name: "Taxi"))
        XCTAssertNil(call.transaction.description)
        XCTAssertNil(mockCreateTransaction.createdTransactions.first?.description)
        XCTAssertNil(sut.afterSaveFailureMessage)
    }

    func testSave_FavoriteSaveFails_KeepsTransactionSaved_TracksAndShowsToast() async throws {
        let errors = registerErrorRecorder()
        mockSaveFavorite.error = TestError.failed
        let viewModel = makeSut()
        await waitUntilLoaded(viewModel)
        viewModel.setFromAmount("12")
        viewModel.setCategory(categoryId: "food")
        viewModel.useName("Taxi")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success, "The transaction is saved; only its favorite isn't")
        XCTAssertEqual(mockCreateTransaction.createdTransactions.count, 1)
        XCTAssertNil(viewModel.state.error)
        XCTAssertEqual(viewModel.afterSaveFailureMessage, Strings.Transactions.formFavoriteSaveFailed)
        XCTAssertEqual(errors.metadata, [["layer": "presentation", "entity_type": "favorite", "operation": "create"]])
    }

    func testSave_PickedFavoriteSaveFails_TracksAsSave() async throws {
        let errors = registerErrorRecorder()
        mockSaveFavorite.error = TestError.failed
        let viewModel = makeSut()
        await waitUntilLoaded(viewModel)
        viewModel.applyFavorite(Favorite(id: "fav-coffee", type: .expense, accountId: "account-1", categoryId: "food"))
        viewModel.setFromAmount("4.5")

        _ = await viewModel.saveTransaction()

        XCTAssertEqual(errors.metadata, [["layer": "presentation", "entity_type": "favorite", "operation": "save"]])
    }

    func testEdit_Save_WithoutStarSelection_SavesNoFavorite() async {
        seedTransaction()
        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)
        viewModel.setFromAmount("25")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockSaveFavorite.calls.isEmpty, "Editing isn't matched back to a favorite")
    }

    func testEdit_Save_WithPickedFavorite_SavesItAndKeepsTheDescription() async throws {
        seedTransaction()
        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)
        viewModel.applyFavorite(Favorite(id: "fav-coffee", type: .expense, amount: 4.5, accountId: "account-1", categoryId: "food", description: "Coffee"))

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(mockSaveFavorite.calls.first?.target, .existing(id: "fav-coffee"))
        let transaction = try XCTUnwrap(mockUpdateTransaction.updatedTransactions.first)
        XCTAssertEqual(transaction.description, "Original", "The favorite's name is never written into description")
    }

    // MARK: - Tags Row Tests

    func testRecentTags_LoadedOnInit() async {
        let viewModel = makeSut(
            getRecentTagsUseCase: MockGetRecentTagsUseCase(["groceries", "transport"]),
            recordTagUsageUseCase: MockRecordTagUsageUseCase()
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.state.tags.map(\.value), ["groceries", "transport"])
    }

    func testSaveTransaction_RecordsTagUsage() async throws {
        let recordUC = MockRecordTagUsageUseCase()
        sut = makeSut(recordTagUsageUseCase: recordUC)
        await waitUntilLoaded(sut)

        sut.setFromAmount("50")
        sut.setFromAccountId(accountId: "account-1")
        sut.setTags(["groceries", "coffee"])

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(recordUC.recorded, ["coffee", "groceries"])
    }

    func testSetTags_Normalizes() async {
        await waitUntilLoaded(sut)

        sut.setTags(["  Costco\n", "costco", "Weekly"])

        XCTAssertEqual(sut.tags, ["costco", "weekly"])
    }

    func testTagRowTags_PutsSelectedFirst() async {
        let viewModel = makeSut(
            getRecentTagsUseCase: MockGetRecentTagsUseCase(["a", "b", "c", "d", "e", "f"]),
            recordTagUsageUseCase: MockRecordTagUsageUseCase()
        )
        await waitUntilLoaded(viewModel)

        viewModel.setTags(["z", "b"])

        XCTAssertEqual(viewModel.state.tags.map(\.value), ["b", "z", "a", "c", "d", "e", "f"])
    }

    func testTagRowTags_FillsFromAllTagsWhenNoRecentsTracked() async throws {
        let viewModel = makeSut(
            recordTagUsageUseCase: MockRecordTagUsageUseCase(),
            getTagsUseCase: MockGetTagsUseCase(["groceries", "transport", "salary", "rent", "travel", "coffee"])
        )
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.state.tags.map(\.value), ["groceries", "transport", "salary", "rent", "travel"])
    }

    // MARK: - Favorite Heart Tests

    func testIsFavoriteFilled_WhenNameEnteredOrFavoritePicked() async {
        await waitUntilLoaded(sut)

        XCTAssertFalse(sut.state.isFavorite)
        sut.useName("Coffee")
        XCTAssertTrue(sut.state.isFavorite)
        sut.clearName()
        XCTAssertFalse(sut.state.isFavorite)
        sut.applyFavorite(Favorite(type: .expense, accountId: "account-1", categoryId: "food", description: "Lunch"))
        XCTAssertTrue(sut.state.isFavorite)
        XCTAssertEqual(sut.description, "")
    }

    // MARK: - Save Rules Tests

    func testSave_ZeroAmount_IsInvalid() async {
        await waitUntilLoaded(sut)

        sut.setFromAccountId(accountId: "account-1")
        sut.setFromAmount("0")

        XCTAssertFalse(sut.state.isValid, "Without drafts a zero amount can't be saved")
    }

    func testSave_NeverCreatesDraft() async throws {
        await waitUntilLoaded(sut)

        sut.setFromAmount("10")
        sut.setFromAccountId(accountId: "account-1")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(mockCreateTransaction.createdTransactions.first?.isDraft, false)
    }

    func testSave_RecordsTagUsage() async {
        let recordUC = MockRecordTagUsageUseCase()
        let viewModel = makeSut(recordTagUsageUseCase: recordUC)
        await waitUntilLoaded(viewModel)

        viewModel.setFromAmount("10")
        viewModel.setTags(["coffee"])

        let success = await viewModel.saveTransaction()
        await letPendingTasksRun()

        XCTAssertTrue(success)
        XCTAssertFalse(recordUC.recorded.isEmpty)
    }

    func testSaveTitle_NamesType() async {
        await waitUntilLoaded(sut)

        XCTAssertEqual(sut.state.saveTitle, Strings.Transactions.formSaveExpense)
        sut.setType(.income)
        XCTAssertEqual(sut.state.saveTitle, Strings.Transactions.formSaveIncome)
        sut.setType(.transfer)
        XCTAssertEqual(sut.state.saveTitle, Strings.Transactions.formSaveTransfer)
    }

    // MARK: - Exchange Rate Tests

    func testExchangeRate_CrossCurrencyTransfer_ShowsRate() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-2")

        XCTAssertEqual(sut.state.exchangeRateText, Strings.Transactions.formExchangeRate(
            from: "USD",
            rate: AddTransactionSheetViewModel.rateFormatter.string(from: 0.5) ?? "",
            to: "EUR"
        ))
    }

    func testExchangeRate_SameCurrencyOrExpense_IsNil() async {
        await waitUntilLoaded(sut)

        XCTAssertNil(sut.state.exchangeRateText)
        sut.setType(.transfer)
        sut.setFromAccountId(accountId: "account-1")
        sut.setToAccountId(accountId: "account-3")
        XCTAssertNil(sut.state.exchangeRateText)
    }

    func testTransfer_PickingFromAccount_KeepsFocusOnTo() async {
        await waitUntilLoaded(sut)

        sut.setType(.transfer)
        sut.selectAmountSection(.to)
        sut.setFromAccountId(accountId: "account-3")

        XCTAssertEqual(selectedAmountSection(sut.state), .to)
    }

    // MARK: - Favorite Sheet Tests

    func testUseName_DoesNotSetDescription() async {
        await waitUntilLoaded(sut)

        sut.useName("Late night pizza")

        XCTAssertEqual(sut.description, "", "The name is the favorite's, not the transaction's (ADR 0066)")
    }

    func testUseName_SetsPendingName() async {
        await waitUntilLoaded(sut)

        sut.useName("Late night pizza")

        XCTAssertEqual(sut.favoriteSelection, .newName("Late night pizza"))
    }

    func testUseName_TrimsAndClearsPendingWhenEmpty() async {
        await waitUntilLoaded(sut)

        sut.useName("   ")

        XCTAssertEqual(sut.description, "")
        XCTAssertEqual(sut.favoriteSelection, .none)
    }

    func testApplyFavorite_ClearsPendingName() async {
        await waitUntilLoaded(sut)

        sut.useName("Pending name")
        let favorite = Favorite(
            type: .expense,
            amount: 4.5,
            accountId: "account-1",
            categoryId: "food",
            description: "Morning Coffee",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(sut.favoriteSelection, .favorite(id: favorite.id))
        XCTAssertEqual(sut.description, "")
    }

    func testApplyFavorite_Transfer_AppliesBothAccountsWithoutCategory() async {
        await waitUntilLoaded(sut)

        let favorite = Favorite(
            type: .transfer,
            amount: 100,
            accountId: "account-1",
            toAccountId: "account-2",
            description: "Savings",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(sut.currentTransactionType, .transfer)
        XCTAssertTrue(isTransfer(sut.state))
        XCTAssertEqual(fromAmountValue(sut.state), "100")
        XCTAssertEqual(fromAccountTitle(sut.state), "USD Account")
        XCTAssertEqual(toAccountTitle(sut.state), "EUR Account")
    }

    func testApplyFavorite_DeletedAccountId_FallsBackToDefaultAccount() async {
        await waitUntilLoaded(sut)

        mockUserDefaults.defaultAccountId = "account-2"
        let favorite = Favorite(
            type: .expense,
            amount: 5,
            accountId: "deleted-account",
            categoryId: "food",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(fromAccountTitle(sut.state), "EUR Account")
    }

    func testClearName_ClearsAll() async {
        await waitUntilLoaded(sut)

        sut.useName("Some name")
        XCTAssertEqual(sut.favoriteSelection, .newName("Some name"))

        sut.clearName()

        XCTAssertEqual(sut.description, "")
        XCTAssertEqual(sut.favoriteSelection, .none)
    }

    func testApplyFavorite_AppliesFavoriteProperties() async {
        await waitUntilLoaded(sut)

        let favorite = Favorite(
            type: .expense,
            amount: 15.5,
            accountId: "account-1",
            categoryId: "food",
            description: "Lunch",
            tags: ["food", "work"],
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(sut.currentTransactionType, .expense)
        XCTAssertEqual(sut.description, "", "A favorite fills everything but description (ADR 0066)")
        XCTAssertEqual(fromAmountValue(sut.state), "15.5")
        XCTAssertEqual(sut.favoriteSelection, .favorite(id: favorite.id))
        XCTAssertEqual(selectedTags(sut.state), ["food", "work"])
    }

    func testApplyFavorite_Income_AppliesAmountToFormAmount() async {
        await waitUntilLoaded(sut)

        let favorite = Favorite(
            type: .income,
            amount: 800,
            accountId: "account-1",
            categoryId: "food",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(sut.currentTransactionType, .income)
        XCTAssertEqual(fromAmountValue(sut.state), "800")
        XCTAssertEqual(toAmountValue(sut.state), "")
    }

    func testApplyFavorite_WithoutAmount_UsesZero() async {
        await waitUntilLoaded(sut)

        let favorite = Favorite(
            type: .expense,
            amount: nil,
            accountId: "account-1",
            categoryId: "food",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(fromAmountValue(sut.state), "0")
    }

    func testApplyFavorite_EmptyAccountId_FallsBackToDefaultAccount() async {
        await waitUntilLoaded(sut)

        mockUserDefaults.defaultAccountId = "account-2"
        let favorite = Favorite(
            type: .expense,
            amount: 5,
            accountId: "",
            categoryId: "food",
            order: 0
        )
        sut.applyFavorite(favorite)

        XCTAssertEqual(fromAccountTitle(sut.state), "EUR Account")
    }
}

// MARK: - Split (B5)

extension AddTransactionRedesignedViewModelTests {
    // MARK: - Entry table

    func testSplit_ZeroAmount_NoCategory_OpensReceiptTotal() async {
        await waitUntilLoaded(sut)

        sut.beginSplit()

        XCTAssertNotNil(sut.state.split)
        XCTAssertEqual(sut.state.split?.input?.kind, .total)
    }

    func testSplit_ZeroAmount_Category_OpensReceiptTotal_ThenAddCategory() async {
        await waitUntilLoaded(sut)
        sut.setCategory(categoryId: "food")

        sut.beginSplit()
        XCTAssertEqual(sut.state.split?.input?.kind, .total)
        typeOnSplitSheet("120")
        sut.confirmSplitSheet()

        XCTAssertEqual(sut.state.split?.input?.kind, .part(isEditing: false))
        XCTAssertEqual(sut.state.split?.input?.category.title, "Food")
        XCTAssertEqual(sut.state.split?.input?.amountValue, "", "The category amount starts empty")
    }

    func testSplit_Amount_NoCategory_AmountBecomesTotal_NoSheet() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")

        sut.beginSplit()

        let split = sut.state.split
        XCTAssertNotNil(split)
        XCTAssertNil(split?.input)
        XCTAssertEqual(split?.totalValue, "120")
        guard case .remaining = split?.balance else { return XCTFail("Expected Assign remaining") }
    }

    func testSplit_Amount_Category_OpensAddCategory() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.setCategory(categoryId: "food")

        sut.beginSplit()

        XCTAssertEqual(sut.state.split?.input?.kind, .part(isEditing: false))
        XCTAssertEqual(sut.state.split?.input?.amountValue, "")
        XCTAssertEqual(
            sut.state.split?.input?.hint,
            Strings.Transactions.splitLeftHint(CurrencyFormatter.format(amount: 120, currencyCode: "USD"))
        )
    }

    func testSplit_CancelFirstSheet_RestoresAddTransaction() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.setCategory(categoryId: "food")

        sut.beginSplit()
        sut.cancelSplitSheet()

        XCTAssertNil(sut.state.split)
        XCTAssertEqual(fromAmountValue(sut.state), "120")
        XCTAssertEqual(categoryTitle(sut.state), "Food")
    }

    func testSplit_CancelFirstSheet_ZeroAmount_RestoresAddTransaction() async {
        await waitUntilLoaded(sut)

        sut.beginSplit()
        sut.cancelSplitSheet()

        XCTAssertNil(sut.state.split)
        XCTAssertTrue(sut.state.isSplitAvailable)
    }

    func testSplit_KeepsAccountTagsAndNote() async {
        await waitUntilLoaded(sut)
        sut.setFromAccountId(accountId: "account-3")
        sut.setTags(["costco"])
        sut.setNotes("Weekly")
        sut.setFromAmount("50")

        sut.beginSplit()

        XCTAssertEqual(fromAccountTitle(sut.state), "USD Savings")
        XCTAssertEqual(selectedTags(sut.state), ["costco"])
        XCTAssertEqual(sut.state.notes, "Weekly")
    }

    // MARK: - Forms

    func testBeginSplit_ShowsASplitFormWithTheAccountAndTotal() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAccountId(accountId: "account-3")
        sut.setFromAmount("120")

        sut.beginSplit()

        let split = try XCTUnwrap(sut.split)
        XCTAssertEqual(split.state.totalValue, "120")
        guard case .loaded(_, let accountTitle, _) = split.state.account else { return XCTFail("Expected the account row") }
        XCTAssertEqual(accountTitle, "USD Savings")
        XCTAssertNil(sut.repeatButton, "A split can't repeat")
        XCTAssertEqual(sut.currentTransactionType, .expense)
    }

    func testBeginSplit_Income_KeepsTheType() async {
        await waitUntilLoaded(sut)
        sut.setType(.income)

        sut.beginSplit()

        XCTAssertEqual(sut.split?.state.kind, .income)
        XCTAssertEqual(sut.currentTransactionType, .income)
    }

    func testCancelFirstSheet_ReturnsToTheSamePlainForm() async {
        await waitUntilLoaded(sut)
        let plain = sut.plain
        sut.beginSplit()

        sut.cancelSplitSheet()

        guard case .plain(let shown) = sut.content else { return XCTFail("Expected the plain form") }
        XCTAssertTrue(shown === plain)
    }

    // MARK: - Availability

    func testSplit_HiddenForTransfer() async {
        await waitUntilLoaded(sut)
        sut.setType(.transfer)

        XCTAssertFalse(sut.state.isSplitAvailable)
        sut.beginSplit()
        XCTAssertNil(sut.state.split)
    }

    func testSplit_HiddenWhenEditing() async {
        seedTransaction()
        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        XCTAssertFalse(viewModel.state.isSplitAvailable)
    }

    func testSplit_TypeIsLocked() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("10")
        sut.beginSplit()

        sut.setType(.transfer)
        XCTAssertEqual(sut.currentTransactionType, .expense)
        sut.setType(.income)
        XCTAssertEqual(sut.currentTransactionType, .expense, "Rows keep categories of the locked type")
    }

    // MARK: - Over total and save

    func testSplit_SaveEnabledOnlyWhenFullyAssigned() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("100")
        sut.beginSplit()
        XCTAssertFalse(sut.state.isValid)

        addSplitRow(category: "food", amount: "60")
        XCTAssertFalse(sut.state.isValid)

        sut.assignSplitRemaining()
        sut.setSplitCategory("food")
        XCTAssertTrue(sut.state.isValid)
    }

    func testSplit_Over_ShowsWarning_AndSetTotalFixesIt() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "130")

        let split = try? XCTUnwrap(sut.state.split)
        XCTAssertEqual(split?.isOver, true)
        XCTAssertEqual(split?.totalValue, "120", "The total never changes on its own")
        guard case .over = split?.balance else { return XCTFail("Expected the over warning") }
        XCTAssertFalse(sut.state.isValid)

        sut.setSplitTotalToAssigned()

        XCTAssertEqual(sut.state.split?.totalValue, "130")
        XCTAssertEqual(sut.state.split?.isOver, false)
        XCTAssertTrue(sut.state.isValid)
    }

    func testSplit_LoweringTotal_ProducesOverState() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("100")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "100")

        sut.editSplitTotal()
        sut.pressSplitKey(.delete)
        sut.confirmSplitSheet()

        XCTAssertEqual(sut.state.split?.isOver, true)
    }

    func testSplit_Save_CreatesOnlyThePartsWithANewGroupIdAndTheSharedFields() async throws {
        await waitUntilLoaded(sut)
        sut.setTags(["costco"])
        sut.setNotes("Weekly")
        sut.setFromAmount("100")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "food", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockCreateTransaction.createdTransactions.isEmpty)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertFalse(call.isEditing)
        XCTAssertNotNil(UUID(uuidString: call.groupId), "a new split gets a random UUID")
        XCTAssertEqual(call.parts.map(\.fromAmount), [60, 40], "only the parts, no parent")
        XCTAssertTrue(call.parts.allSatisfy { $0.groupId == call.groupId })
        XCTAssertTrue(call.parts.allSatisfy { $0.fromAccountId == "account-1" })
        XCTAssertTrue(call.parts.allSatisfy { $0.tags == ["costco"] && $0.notes == "Weekly" }, "every part carries them")
    }

    func testSplit_SaveIncome_UsesToSide() async throws {
        await waitUntilLoaded(sut)
        sut.setType(.income)
        sut.setFromAmount("50")
        sut.beginSplit()
        addSplitRow(category: "salary", amount: "50")

        _ = await sut.saveTransaction()

        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertEqual(call.parts.first?.toAmount, 50)
        XCTAssertEqual(call.parts.first?.toAccountId, "account-1")
    }

    // MARK: - Editing a saved split

    func testEditSplit_LoadsRows_AndSavesAsEdit() async throws {
        let created = Date(timeIntervalSince1970: 100)
        mockGetTransactions.transactionsToReturn = [
            Transaction(
                id: "c1", type: .expense, fromAmount: 10, fromAccountId: "account-1",
                categoryId: "food", groupId: "group", createdAt: created
            ),
            Transaction(
                id: "c2", type: .expense, fromAmount: 20, fromAccountId: "account-1",
                categoryId: "food", groupId: "group", createdAt: created.addingTimeInterval(1)
            )
        ]
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        let split = try XCTUnwrap(viewModel.state.split)
        XCTAssertEqual(split.rows.map(\.id), ["c1", "c2"])
        XCTAssertEqual(split.totalValue, "30")
        XCTAssertFalse(viewModel.state.isSplitAvailable)

        viewModel.deleteSplitRow(id: "c1")
        viewModel.setSplitTotalToAssigned()
        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertTrue(call.isEditing)
        XCTAssertEqual(call.groupId, "group", "editing keeps the split's group id")
        XCTAssertEqual(call.parts.map(\.id), ["c2"])
        XCTAssertEqual(call.parts.first?.createdAt, created.addingTimeInterval(1))
    }

    /// Parts that disagree after concurrent edits: the form shows every tag and the longest note,
    /// and saving writes them on every part again.
    func testEditSplit_PartsThatDisagree_SaveTheMergedFieldsOnEveryPart() async throws {
        mockGetTransactions.transactionsToReturn = [
            Transaction(
                id: "c1", type: .expense, fromAmount: 10, fromAccountId: "account-1",
                categoryId: "food", notes: "Weekly shop", tags: ["costco"], groupId: "group"
            ),
            Transaction(
                id: "c2", type: .expense, fromAmount: 20, fromAccountId: "account-1",
                categoryId: "food", notes: "Weekly", tags: ["Imported"], groupId: "group"
            )
        ]
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(selectedTags(viewModel.state), ["costco", "imported"])
        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertTrue(call.parts.allSatisfy { $0.tags == ["costco", "imported"] && $0.notes == "Weekly shop" })
    }

    /// Editing a plain transaction into a split: its first part keeps the transaction's id, so the
    /// transaction is updated instead of left next to the new parts.
    func testEdit_PlainTransaction_StaysOutOfSplitMode_AndSavesNormally() async throws {
        seedTransaction()
        let viewModel = makeSut(mode: .edit(transactionId: "tx-1"))
        await waitUntilLoaded(viewModel)

        XCTAssertNil(viewModel.state.split)
        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertTrue(mockSaveGroup.calls.isEmpty)
        XCTAssertEqual(mockUpdateTransaction.updatedTransactions.first?.id, "tx-1")
    }

    // MARK: - Save details

    func testSplit_Save_PartsKeepTheirCategoriesAndShareTypeAccountAndDate() async throws {
        mockObserveCategories.send([
            SpendingCategory(id: "food", name: "Food", parentCategoryId: nil, icon: "cart"),
            SpendingCategory(id: "transport", name: "Transport", parentCategoryId: nil, icon: "bus")
        ])
        await waitUntilLoaded(sut)
        sut.setFromAmount("100")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "60")
        addSplitRow(category: "transport", amount: "40")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertEqual(call.parts.map(\.categoryId), ["food", "transport"])
        XCTAssertTrue(call.parts.allSatisfy { $0.type == .expense })
        XCTAssertTrue(call.parts.allSatisfy { $0.toAmount == 0 && $0.toAccountId.isEmpty })
        XCTAssertTrue(call.parts.allSatisfy { $0.date == sut.state.dateValue })
    }

    func testSplit_SaveIncome_UsesOnlyTheToSide() async throws {
        await waitUntilLoaded(sut)
        sut.setType(.income)
        sut.setFromAmount("50")
        sut.beginSplit()
        addSplitRow(category: "salary", amount: "50")

        let success = await sut.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        for transaction in call.parts {
            XCTAssertEqual(transaction.type, .income)
            XCTAssertEqual(transaction.fromAmount, 0)
            XCTAssertEqual(transaction.fromAccountId, "")
            XCTAssertEqual(transaction.toAccountId, "account-1")
        }
        XCTAssertEqual(call.parts.first?.categoryId, "salary")
    }

    func testSplit_SaveFails_ReturnsFalse_ShowsError_SkipsTagUsage() async {
        let recordUC = MockRecordTagUsageUseCase()
        let viewModel = makeSut(recordTagUsageUseCase: recordUC)
        await waitUntilLoaded(viewModel)
        mockSaveGroup.error = TestError.failed
        viewModel.setTags(["costco"])
        viewModel.setFromAmount("10")
        viewModel.beginSplit()
        viewModel.assignSplitRemaining()
        viewModel.setSplitCategory("food")

        let success = await viewModel.saveTransaction()

        XCTAssertFalse(success)
        XCTAssertEqual(viewModel.state.error, "Test failure")
        XCTAssertTrue(recordUC.recorded.isEmpty)
    }

    func testSplit_Save_RecordsTagsAndLastUsedAccount() async {
        let recordUC = MockRecordTagUsageUseCase()
        let viewModel = makeSut(recordTagUsageUseCase: recordUC)
        await waitUntilLoaded(viewModel)
        viewModel.setFromAccountId(accountId: "account-3")
        viewModel.setTags(["costco"])
        viewModel.setFromAmount("10")
        viewModel.beginSplit()
        viewModel.assignSplitRemaining()
        viewModel.setSplitCategory("food")

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertEqual(recordUC.recorded, ["costco"])
        XCTAssertEqual(mockUserDefaults.lastUsedAccountId, "account-3")
    }

    func testSaveTitle_InSplitMode_IsSave() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("10")

        sut.beginSplit()

        XCTAssertEqual(sut.state.saveTitle, Strings.Transactions.formSave)
    }

    // MARK: - Cancelling later sheets

    func testSplit_CancelAfterFirstSheetDone_KeepsSplit() async {
        await waitUntilLoaded(sut)
        sut.setCategory(categoryId: "food")
        sut.beginSplit()
        typeOnSplitSheet("120")
        sut.confirmSplitSheet()

        sut.cancelSplitSheet()

        XCTAssertNotNil(sut.state.split, "Only the first sheet reverts")
        XCTAssertEqual(sut.state.split?.totalValue, "120")
        XCTAssertNil(sut.state.split?.input)
    }

    func testSplit_CancelTotalEdit_KeepsTotal() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("80")
        sut.beginSplit()

        sut.editSplitTotal()
        sut.pressSplitKey(.digit(9))
        sut.cancelSplitSheet()

        XCTAssertEqual(sut.state.split?.totalValue, "80")
    }

    func testSplit_CancelRevert_ThenBeginAgain_UsesRestoredValues() async {
        await waitUntilLoaded(sut)
        sut.setFromAmount("30")
        sut.setCategory(categoryId: "food")
        sut.beginSplit()
        sut.cancelSplitSheet()

        sut.beginSplit()

        XCTAssertEqual(sut.state.split?.totalValue, "30")
        XCTAssertEqual(sut.state.split?.input?.category.title, "Food")
    }

    // MARK: - Editing saved splits

    func testEditSplit_Income_LoadsTotalAndRowsFromTheToSide() async throws {
        mockGetTransactions.transactionsToReturn = [
            Transaction(
                id: "c1", type: .income, fromAmount: 0, toAmount: 50, fromAccountId: "",
                toAccountId: "account-1", categoryId: "salary", groupId: "group",
                createdAt: Date(timeIntervalSince1970: 1)
            ),
            Transaction(
                id: "c2", type: .income, fromAmount: 0, toAmount: 20, fromAccountId: "",
                toAccountId: "account-1", categoryId: "salary", groupId: "group",
                createdAt: Date(timeIntervalSince1970: 2)
            )
        ]
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        let split = try XCTUnwrap(viewModel.state.split)
        XCTAssertEqual(viewModel.currentTransactionType, .income)
        XCTAssertEqual(split.totalValue, "70")
        XCTAssertEqual(split.rows.map(\.id), ["c1", "c2"])
    }

    func testEditSplit_EditRow_KeepsIdsAndCreationDates() async throws {
        let childCreated = Date(timeIntervalSince1970: 20)
        mockGetTransactions.transactionsToReturn = [
            Transaction(
                id: "c1", type: .expense, fromAmount: 30, fromAccountId: "account-1",
                categoryId: "food", groupId: "group", createdAt: childCreated
            )
        ]
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        viewModel.editSplitRow(id: "c1")
        viewModel.pressSplitKey(.delete)
        viewModel.pressSplitKey(.delete)
        viewModel.pressSplitKey(.digit(2))
        viewModel.pressSplitKey(.digit(0))
        viewModel.confirmSplitSheet()
        viewModel.addSplitCategory()
        viewModel.setSplitCategory("food")
        viewModel.pressSplitKey(.digit(1))
        viewModel.pressSplitKey(.digit(0))
        viewModel.confirmSplitSheet()
        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        let call = try XCTUnwrap(mockSaveGroup.calls.first)
        XCTAssertTrue(call.isEditing)
        XCTAssertNil(call.parts.first?.createdBy)
        XCTAssertEqual(call.parts.first?.id, "c1")
        XCTAssertEqual(call.parts.first?.fromAmount, 20)
        XCTAssertEqual(call.parts.first?.createdAt, childCreated)
        XCTAssertEqual(call.parts.count, 2)
        XCTAssertNotEqual(call.parts.last?.id, "c1", "A new row gets a new id")
    }

    func testEditSplit_NoPartsLeft_ClosesWithToast_AndDoesNotSave() async {
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        XCTAssertNil(viewModel.state.split)
        let saved = await viewModel.saveTransaction()
        XCTAssertFalse(saved)
        XCTAssertTrue(mockSaveGroup.calls.isEmpty)
        XCTAssertTrue(mockUpdateTransaction.updatedTransactions.isEmpty)
    }

    func testEditSplit_ChildWithoutCategory_StaysWithoutCategoryOnSave() async throws {
        mockGetTransactions.transactionsToReturn = [
            Transaction(id: "c1", type: .expense, fromAmount: 10, fromAccountId: "account-1", groupId: "group")
        ]
        let viewModel = makeSut(mode: .edit(transactionId: "group"))
        await waitUntilLoaded(viewModel)

        XCTAssertEqual(viewModel.state.split?.rows.first?.title, Strings.Transactions.formNoCategory)
        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        XCTAssertNil(try XCTUnwrap(mockSaveGroup.calls.first).parts.first?.categoryId)
    }

    // MARK: - Display texts

    func testSplitDisplay_ProgressAndRemainingTexts() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "95.40")

        let split = try XCTUnwrap(sut.state.split)
        XCTAssertEqual(split.progressText, Strings.Transactions.splitProgress(assigned: usd("95.40"), total: usd("120")))
        XCTAssertEqual(split.rows.first?.amountText, usd("95.40"))
        guard case .remaining(let text) = split.balance else { return XCTFail("Expected Assign remaining") }
        XCTAssertEqual(text, usd("24.60"))
    }

    func testSplitDisplay_OverTexts() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "130")

        guard case let .over(overBy, newTotal) = try XCTUnwrap(sut.state.split).balance else {
            return XCTFail("Expected the over warning")
        }
        XCTAssertEqual(overBy, Strings.Transactions.splitOverBy(usd("10")))
        XCTAssertEqual(newTotal, Strings.Transactions.splitNewTotal(usd("130")))
    }

    func testSplitSheet_OverHint_IsNegative_AndAddStaysAvailable() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("120")
        sut.beginSplit()
        sut.addSplitCategory()
        sut.setSplitCategory("food")
        typeOnSplitSheet("130")

        let sheet = try XCTUnwrap(sut.state.split?.input)
        XCTAssertEqual(sheet.hint, Strings.Transactions.splitOverHint(usd("10")))
        XCTAssertTrue(sheet.isHintNegative)
        XCTAssertEqual(sheet.confirmTitle, Strings.Common.add)
        XCTAssertTrue(sheet.isConfirmEnabled)
    }

    func testSplitSheet_EditingRow_SaysDone_AndHintExcludesThatRow() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("100")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "40")
        let rowId = try XCTUnwrap(sut.state.split?.rows.first?.id)

        sut.editSplitRow(id: rowId)

        let sheet = try XCTUnwrap(sut.state.split?.input)
        XCTAssertEqual(sheet.kind, .part(isEditing: true))
        XCTAssertEqual(sheet.title, Strings.Transactions.splitEditCategoryTitle)
        XCTAssertEqual(sheet.confirmTitle, Strings.Common.done)
        XCTAssertEqual(sheet.amountValue, "40")
        XCTAssertEqual(sheet.hint, Strings.Transactions.splitLeftHint(usd("60")))
        XCTAssertFalse(sheet.isHintNegative)
    }

    func testSplitDisplay_RowWhoseCategoryWasDeleted_ShowsNoCategory() async throws {
        await waitUntilLoaded(sut)
        sut.setFromAmount("10")
        sut.beginSplit()
        addSplitRow(category: "food", amount: "10")

        mockObserveCategories.send([
            SpendingCategory(id: "salary", name: "Salary", parentCategoryId: nil, icon: "briefcase", type: .income)
        ])
        await waitUntil { self.sut.state.split?.rows.first?.title == Strings.Transactions.formNoCategory }

        XCTAssertNil(try XCTUnwrap(sut.state.split?.rows.first).iconId)
    }

    // MARK: - Helpers

    /// Formatted like the split texts; the amount is a decimal string so it stays exact.
    private func usd(_ amount: String) -> String {
        CurrencyFormatter.format(amount: Decimal(string: amount) ?? 0, currencyCode: "USD")
    }

    private func typeOnSplitSheet(_ digits: String) {
        for character in digits {
            if let digit = character.wholeNumberValue {
                sut.pressSplitKey(.digit(digit))
            } else if character == "." {
                sut.pressSplitKey(.decimalSeparator)
            }
        }
    }

    private func addSplitRow(category: String, amount: String) {
        sut.addSplitCategory()
        sut.setSplitCategory(category)
        typeOnSplitSheet(amount)
        sut.confirmSplitSheet()
    }
}

// MARK: - Private Methods

private extension AddTransactionRedesignedViewModelTests {
    /// Records `trackError` metadata through the Container's analytics service.
    func registerErrorRecorder() -> ErrorMetadataRecorder {
        let recorder = ErrorMetadataRecorder()
        Container.shared.analyticsService.register { recorder }
        return recorder
    }

    func applePayDraft(category: String? = nil) -> Transaction {
        Transaction(id: "draft-1", type: .expense, fromAmount: 12, fromAccountId: "account-1", categoryId: category, isDraft: true)
    }

    func savedEntryMethods(source: AddTransactionPrefill.Source) async -> [String] {
        let analytics = EntryMethodRecorder()
        Container.shared.analyticsService.register { analytics }
        let viewModel = makeSut(
            mode: .create(prefill: AddTransactionPrefill(
                fromAccountId: "account-1",
                categoryId: "food",
                type: .expense,
                fromAmount: 5,
                source: source
            ))
        )
        await waitUntilLoaded(viewModel)

        let success = await viewModel.saveTransaction()

        XCTAssertTrue(success)
        return analytics.entryMethods
    }
}

private final class EntryMethodRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var entryMethods: [String] = []

    func track(_ event: AnalyticsEvent) {
        if let method = event.parameters["entry_method"] {
            entryMethods.append(method)
        }
    }

    func recordError(_ error: Error, metadata: [String: String]) {}
    func setCollectionEnabled(_ enabled: Bool) {}
}

private final class ErrorMetadataRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var metadata: [[String: String]] = []

    func track(_ event: AnalyticsEvent) {}
    func recordError(_ error: Error, metadata: [String: String]) { self.metadata.append(metadata) }
    func setCollectionEnabled(_ enabled: Bool) {}
}
