import Assets
import CoreDomain
import CoreUtilities
import CurrenciesApi
import WalletPaymentsApi
import XCTest
@testable import WalletPayments

final class WalletPaymentDraftBuilderTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        deps = FakeDraftBuilderDeps()
        deps.accounts.result = .success([rsdAccount, eurAccount])
        deps.defaultAccount.result = .success(rsdAccount)
        deps.currencies.result = .success([rsd, eur, usd])
        deps.defaultCurrencyCode = "EUR"
    }

    // MARK: - Payment in the account's currency

    func testPaymentInTheAccountsCurrency_makesAnExpenseDraftWithTheMerchantInTheNoteOnly() async {
        let made = await makeDraft(amountText: "580\u{A0}RSD")

        let transaction = made.draft.transaction
        XCTAssertEqual(made.draft.id, "draft-1")
        XCTAssertEqual(transaction.type, .expense)
        XCTAssertEqual(transaction.fromAmount, amount("580"))
        XCTAssertEqual(transaction.fromAccountId, rsdAccount.id)
        XCTAssertNil(transaction.description, "the form would take a description as a favorite's name")
        XCTAssertEqual(transaction.notes, note("DebitMastercard", formatted("580", "RSD"), "Pet Zone Sm"))
        XCTAssertEqual(transaction.date, now)
        XCTAssertTrue(transaction.isDraft)
        XCTAssertEqual(made.draft.walletMerchant, "Pet Zone Sm")
        XCTAssertEqual(made.draft.walletCard, "DebitMastercard")
        XCTAssertFalse(made.draft.needsInterpretation)
        XCTAssertEqual(made.account, rsdAccount)
        XCTAssertFalse(made.isConverted)
        XCTAssertTrue(made.issues.isEmpty)
    }

    func testPaymentRemembersItsCard() async {
        _ = await makeDraft(amountText: "580\u{A0}RSD")

        XCTAssertEqual(deps.cards.cards().map(\.name), ["DebitMastercard"])
    }

    func testValuesAreTrimmedAndEmptyCardIsNotRemembered() async {
        let made = await makeDraft(amountText: " 580\u{A0}RSD ", merchant: "  Lidl \n", card: "  ")

        XCTAssertNil(made.draft.transaction.description)
        XCTAssertEqual(made.draft.walletMerchant, "Lidl")
        XCTAssertEqual(made.draft.transaction.notes, note(formatted("580", "RSD"), "Lidl"))
        XCTAssertNil(made.draft.walletCard)
        XCTAssertTrue(deps.cards.cards().isEmpty)
    }

    // MARK: - Card mapping

    func testAssignedCard_goesToItsAccount() async {
        deps.cards.record(cardName: "Visa Debit")
        deps.cards.assign(accountId: eurAccount.id, toCard: "Visa Debit")

        let made = await makeDraft(amountText: "12.50\u{A0}EUR", card: "Visa Debit")

        XCTAssertEqual(made.account, eurAccount)
        XCTAssertEqual(made.draft.transaction.fromAmount, amount("12.50"))
    }

    func testCardAssignedToADeletedAccount_followsTheDefaultAndForgetsIt() async {
        deps.cards.record(cardName: "Visa Debit")
        deps.cards.assign(accountId: "deleted", toCard: "Visa Debit")

        let made = await makeDraft(amountText: "580\u{A0}RSD", card: "Visa Debit")

        XCTAssertEqual(made.account, rsdAccount)
        XCTAssertNil(deps.cards.cards().first?.accountId)
    }

    // MARK: - Currencies

    func testPaymentInAnotherCurrency_isConvertedWithThePaidAmountInTheNote() async {
        // Rates per 1 EUR (the default currency): 1 EUR = 117 RSD.
        let made = await makeDraft(amountText: "1.170\u{A0}RSD", card: "Visa Debit", account: eurAccount)

        XCTAssertEqual(made.draft.transaction.fromAmount, amount("10"))
        XCTAssertTrue(made.isConverted)
        XCTAssertEqual(made.paid, WalletAmount(amount: amount("1170"), currencyCode: "RSD"))
        XCTAssertEqual(made.draft.transaction.notes, note("Visa Debit", formatted("1170", "RSD"), "Pet Zone Sm"))
        XCTAssertTrue(made.issues.isEmpty)
    }

    func testMissingRate_leavesTheAmountForTheUser() async {
        deps.currencies.result = .success([eur, usd])

        let made = await makeDraft(amountText: "580\u{A0}RSD", card: "Visa Debit", account: eurAccount)

        XCTAssertEqual(made.draft.transaction.fromAmount, .zero)
        XCTAssertFalse(made.isConverted)
        XCTAssertEqual(made.issues, [.noRate])
        XCTAssertEqual(made.draft.transaction.notes, note("Visa Debit", formatted("580", "RSD"), "Pet Zone Sm"))
    }

    func testZeroRateCountsAsMissing() async {
        let noRate = Currency(id: "RSD", name: "Dinar", symbol: "RSD", country: "RS", exchangeRate: 0)
        deps.currencies.result = .success([noRate, eur])

        let made = await makeDraft(amountText: "580\u{A0}RSD", card: "Visa Debit", account: eurAccount)

        XCTAssertEqual(made.issues, [.noRate])
        XCTAssertEqual(made.draft.transaction.fromAmount, .zero)
    }

    func testUnreadableCurrencies_doNotConvertOneToOne() async {
        deps.currencies.result = .failure(TestError())

        let made = await makeDraft(amountText: "580\u{A0}RSD", card: "Visa Debit", account: eurAccount)

        XCTAssertEqual(made.issues, [.noRate])
        XCTAssertEqual(made.draft.transaction.fromAmount, .zero)
    }

    func testSymbolResolvesToTheAccountsCurrency() async {
        let usdAccount = Account(id: "usd", name: "Card", type: .bankAccount, currencyCode: "USD")
        deps.accounts.result = .success([usdAccount])
        deps.defaultAccount.result = .success(usdAccount)

        let made = await makeDraft(amountText: "$4.50")

        XCTAssertEqual(made.draft.transaction.fromAmount, amount("4.50"))
        XCTAssertTrue(made.issues.isEmpty)
    }

    // MARK: - Failure paths

    func testUnreadableAmount_savesADraftWithoutAmountAndTheRawText() async {
        let made = await makeDraft(amountText: "abc")

        XCTAssertEqual(made.draft.transaction.fromAmount, .zero)
        XCTAssertEqual(made.draft.transaction.fromAccountId, rsdAccount.id)
        XCTAssertNil(made.paid)
        XCTAssertEqual(made.issues, [.amountUnreadable])
        XCTAssertEqual(made.draft.transaction.notes, note("DebitMastercard", "abc", "Pet Zone Sm"))
    }

    func testMissingAmount_isLeftOutOfTheNote() async {
        let made = await makeDraft(amountText: "")

        XCTAssertEqual(made.issues, [.amountUnreadable])
        XCTAssertEqual(made.draft.transaction.notes, note("DebitMastercard", "Pet Zone Sm"))
    }

    func testNoAccountAtAll_keepsTheAmountAsPaid() async {
        deps.accounts.result = .success([])
        deps.defaultAccount.result = .success(nil)

        let made = await makeDraft(amountText: "580\u{A0}RSD")

        XCTAssertNil(made.account)
        XCTAssertEqual(made.draft.transaction.fromAccountId, "")
        XCTAssertEqual(made.draft.transaction.fromAmount, amount("580"))
        XCTAssertEqual(made.issues, [.noAccount])
        XCTAssertEqual(made.draft.transaction.notes, note("DebitMastercard", formatted("580", "RSD"), "Pet Zone Sm"))
    }

    func testUnreadableAccounts_makeADraftWithoutAccountAndKeepTheCardsAssignment() async {
        deps.cards.record(cardName: "Visa Debit")
        deps.cards.assign(accountId: eurAccount.id, toCard: "Visa Debit")
        deps.accounts.result = .failure(TestError())

        let made = await makeDraft(amountText: "580\u{A0}RSD", card: "Visa Debit")

        XCTAssertNil(made.account)
        XCTAssertEqual(made.issues, [.noAccount])
        XCTAssertEqual(deps.cards.cards().first?.accountId, eurAccount.id)
    }

    func testUnreadableDefaultAccount_makesADraftWithoutAccount() async {
        deps.defaultAccount.result = .failure(TestError())

        let made = await makeDraft(amountText: "580\u{A0}RSD")

        XCTAssertNil(made.account)
        XCTAssertEqual(made.issues, [.noAccount])
    }

    // MARK: - Merchant category

    func testLearnedMerchant_DraftGetsItsCategory() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "pet zone sm", categoryId: "pets"))]
        deps.categories.result = .success([groceries, pets])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Pet Zone Sm")

        XCTAssertEqual(made.draft.transaction.categoryId, "pets", "found under the merchant's key, whatever the case")
        XCTAssertEqual(made.category, pets)
    }

    func testUnknownMerchant_DraftHasNoCategory() async {
        deps.categories.result = .success([groceries, pets])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
        XCTAssertNil(made.category)
    }

    /// The mapping isn't cleaned up when its category is deleted, so Undo of the delete brings it back.
    func testMappingToADeletedCategory_IsIgnored_AndWorksAgainOnceTheCategoryIsBack() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]
        deps.categories.result = .success([pets])

        let whileDeleted = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")
        deps.categories.result = .success([pets, groceries])
        let afterUndo = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(whileDeleted.draft.transaction.categoryId)
        XCTAssertEqual(afterUndo.draft.transaction.categoryId, "groceries")
    }

    func testMappingToAnIncomeCategory_IsIgnored() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "salary"))]
        deps.categories.result = .success([SpendingCategory(id: "salary", name: "Salary", type: .income)])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
    }

    func testMappingCantBeRead_DraftIsStillMadeWithoutACategory() async {
        deps.merchants.readError = TestError()
        deps.categories.result = .success([groceries])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
        XCTAssertEqual(made.draft.transaction.fromAmount, amount("580"))
    }

    func testCategoriesCantBeRead_DraftIsStillMadeWithoutACategory() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]
        deps.categories.result = .failure(TestError())

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
    }

    /// Right after an update whose migration emptied the store, before the app was opened.
    func testStoreNotFilledYet_DraftIsStillMadeWithoutACategory() async throws {
        deps.merchants.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]
        deps.categories.result = .success([])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
        XCTAssertEqual(made.draft.transaction.fromAmount, amount("580"))
    }

    func testLookupCancelled_DraftIsStillMadeWithoutACategory() async {
        deps.merchants.readError = CancellationError()
        deps.categories.result = .success([groceries])

        let made = await makeDraft(amountText: "580\u{A0}RSD", merchant: "Lidl")

        XCTAssertNil(made.draft.transaction.categoryId)
        XCTAssertEqual(made.draft.transaction.fromAmount, amount("580"))
    }

    // MARK: - Private Variables

    private var deps: FakeDraftBuilderDeps!
    private let now = Date(timeIntervalSince1970: 1_790_000_000)
    private let locale = Locale(identifier: "en_US")
    private let rsdAccount = Account(id: "rsd", name: "Dinar card", type: .bankAccount, currencyCode: "RSD")
    private let eurAccount = Account(id: "eur", name: "Euro card", type: .bankAccount, currencyCode: "EUR")
    private let rsd = Currency(id: "RSD", name: "Serbian Dinar", symbol: "RSD", country: "RS", exchangeRate: 117)
    private let eur = Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 1)
    private let usd = Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1.1)
    private let groceries = SpendingCategory(id: "groceries", name: "Groceries")
    private let pets = SpendingCategory(id: "pets", name: "Pets")
}

// MARK: - Private Methods

private extension WalletPaymentDraftBuilderTests {
    func makeDraft(
        amountText: String,
        merchant: String = "Pet Zone Sm",
        card: String = "DebitMastercard",
        account: Account? = nil
    ) async -> WalletPaymentDraft {
        if let account {
            deps.cards.record(cardName: card)
            deps.cards.assign(accountId: account.id, toCard: card)
        }
        let builder = WalletPaymentDraftBuilder(deps: deps, locale: locale)
        return await builder.makeDraft(
            for: WalletPayment(amountText: amountText, merchant: merchant, card: card),
            id: "draft-1",
            now: now
        )
    }

    func note(_ parts: String...) -> String {
        Strings.WalletPayments.note(parts.joined(separator: ", "))
    }

    func amount(_ string: String) -> Amount {
        Amount(string: string) ?? .zero
    }

    func formatted(
        _ number: String,
        _ code: String
    ) -> String {
        CurrencyFormatter.format(amount: amount(number).decimal, currencyCode: code, locale: locale)
    }
}
