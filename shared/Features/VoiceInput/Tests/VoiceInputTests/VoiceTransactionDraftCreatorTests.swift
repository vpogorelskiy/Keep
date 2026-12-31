import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import Foundation
import TagsApi
import TransactionsApi
import VoiceInput
import XCTest

final class VoiceTransactionDraftCreatorTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }


    // MARK: - Existing: basic parsing

    func testCreateDraft_phraseOnly_parsesAndCreatesExpenseDraft() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)

        let created = try await makeSUT(accounts: [card], categories: [groceries])
            .createDraft(noteText: "I spent 100 on groceries from card")

        XCTAssertEqual(created.type, .expense)
        XCTAssertEqual(created.fromAmount, 100)
        XCTAssertEqual(created.fromAccountId, "card")
        XCTAssertEqual(created.categoryId, "groceries")
        XCTAssertTrue(created.isDraft)
        XCTAssertEqual(created.notes, Strings.VoiceInput.siriNote("I spent 100 on groceries from card"))
    }

    func testCreateDraft_missingAccount_usesDefaultAccount() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)

        let created = try await makeSUT(accounts: [card], categories: [groceries], defaultAccount: card)
            .createDraft(noteText: "I spent 10 on groceries")

        XCTAssertEqual(created.fromAccountId, "card")
    }

    func testCreateDraft_noDefaultAccount_throws() async throws {
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)

        await XCTAssertThrowsErrorAsync {
            _ = try await self.makeSUT(accounts: [], categories: [groceries], defaultAccount: nil)
                .createDraft(noteText: "I spent 10 on groceries")
        } errorHandler: { error in
            XCTAssertEqual(error as? VoiceTransactionDraftCreator.Error, .noDefaultAccount)
        }
    }

    // MARK: - Category/type reconciliation: only category → type from category

    func testCreateDraft_onlyIncomeCategoryNoKeyword_typeIsIncome() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let consulting = SpendingCategory(id: "consulting", name: "Consulting", type: .income)

        let created = try await makeSUT(accounts: [card], categories: [consulting])
            .createDraft(noteText: "consulting 500")

        XCTAssertEqual(created.type, .income)
        XCTAssertEqual(created.toAmount, 500)
        XCTAssertEqual(created.toAccountId, "card")
        XCTAssertEqual(created.categoryId, "consulting")
    }

    // MARK: - Category/type reconciliation: both recognized → category wins

    func testCreateDraft_incomeCategoryOverridesExpenseKeyword_typeIsIncome() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let consulting = SpendingCategory(id: "consulting", name: "Consulting", type: .income)

        // "spent" is expense keyword, but consulting is an income category
        let created = try await makeSUT(accounts: [card], categories: [consulting])
            .createDraft(noteText: "spent consulting 500")

        XCTAssertEqual(created.type, .income)
        XCTAssertEqual(created.toAmount, 500)
        XCTAssertEqual(created.categoryId, "consulting")
    }

    func testCreateDraft_expenseCategoryOverridesIncomeKeyword_typeIsExpense() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let coffee = SpendingCategory(id: "coffee", name: "Coffee", type: .expense)

        // "received" is income keyword, but coffee is an expense category
        let created = try await makeSUT(accounts: [card], categories: [coffee])
            .createDraft(noteText: "received coffee 5")

        XCTAssertEqual(created.type, .expense)
        XCTAssertEqual(created.fromAmount, 5)
        XCTAssertEqual(created.categoryId, "coffee")
    }

    // MARK: - Category/type reconciliation: only keyword, no category → keyword used

    func testCreateDraft_incomeKeywordNoCategoryMatch_typeIsIncome() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")

        let created = try await makeSUT(accounts: [card], categories: [])
            .createDraft(noteText: "received 100")

        XCTAssertEqual(created.type, .income)
        XCTAssertNil(created.categoryId)
    }

    // MARK: - Overrides

    func testCreateDraft_overridesWin_overParsedValues() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let cash = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)
        let food = SpendingCategory(id: "food", name: "Food", type: .expense)

        let overrides = VoiceTransactionDraftCreator.Overrides(amount: 42, categoryName: "Food", accountName: "Cash")
        let created = try await makeSUT(accounts: [card, cash], categories: [groceries, food])
            .createDraft(noteText: "I spent 100 on groceries from card", overrides: overrides)

        XCTAssertEqual(created.fromAmount, 42)
        XCTAssertEqual(created.fromAccountId, "cash")
        XCTAssertEqual(created.categoryId, "food")
    }

    func testCreateDraft_categoryNameOverrideWithIncomeType_typeFromOverrideCategory() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)
        let salary = SpendingCategory(id: "salary", name: "Salary", type: .income)

        // Parsed text is expense (groceries), but override category is income (salary)
        let overrides = VoiceTransactionDraftCreator.Overrides(amount: 2000, categoryName: "Salary")
        let created = try await makeSUT(accounts: [card], categories: [groceries, salary])
            .createDraft(noteText: "spent 100 on groceries from card", overrides: overrides)

        XCTAssertEqual(created.type, .income)
        XCTAssertEqual(created.categoryId, "salary")
        XCTAssertEqual(created.toAmount, 2000)
    }

    func testCreateDraft_explicitTypeOverrideWins_overCategoryType() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let consulting = SpendingCategory(id: "consulting", name: "Consulting", type: .income)

        // Category says income, but explicit transactionType override says expense
        let overrides = VoiceTransactionDraftCreator.Overrides(transactionType: .expense)
        let created = try await makeSUT(accounts: [card], categories: [consulting])
            .createDraft(noteText: "consulting 500", overrides: overrides)

        XCTAssertEqual(created.type, .expense)
        XCTAssertEqual(created.fromAmount, 500)
    }

    // MARK: - Transfer

    func testCreateDraft_transfer_overridesToAccount_setsToAccountId() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let savings = Account(id: "savings", name: "Savings", type: .bankAccount, currencyCode: "USD")

        let overrides = VoiceTransactionDraftCreator.Overrides(
            amount: 50,
            accountName: "Card",
            toAccountName: "Savings",
            transactionType: .transfer
        )
        let created = try await makeSUT(accounts: [card, savings], categories: [])
            .createDraft(noteText: "", overrides: overrides)

        XCTAssertEqual(created.type, .transfer)
        XCTAssertEqual(created.fromAccountId, "card")
        XCTAssertEqual(created.toAccountId, "savings")
        XCTAssertEqual(created.fromAmount, 50)
        XCTAssertEqual(created.toAmount, 50)
    }

    func testCreateDraft_transfer_overridesToAmount_setsDestinationAmount() async throws {
        let usd = Account(id: "usd", name: "USD", type: .bankAccount, currencyCode: "USD")
        let eur = Account(id: "eur", name: "EUR", type: .bankAccount, currencyCode: "EUR")

        let overrides = VoiceTransactionDraftCreator.Overrides(
            amount: 100,
            toAmount: 85,
            accountName: "USD",
            toAccountName: "EUR",
            transactionType: .transfer
        )
        let created = try await makeSUT(accounts: [usd, eur], categories: [])
            .createDraft(noteText: "", overrides: overrides)

        XCTAssertEqual(created.type, .transfer)
        XCTAssertEqual(created.fromAmount, 100)
        XCTAssertEqual(created.toAmount, 85)
        XCTAssertEqual(created.fromAccountId, "usd")
        XCTAssertEqual(created.toAccountId, "eur")
    }

    // MARK: - Shortcut type reaches the interpreter

    func testCreateDraft_transferShortcut_keepsBothAccountsWhenACategoryWordMatches() async throws {
        // Found on a device: "кредит" (a category) is inside "кредитная", so the parser
        // alone treats the sentence as an expense and drops the second account.
        let debit = Account(id: "debit", name: "Дебетовая карта", type: .bankAccount, currencyCode: "RUB")
        let credit = Account(id: "credit", name: "Кредитная карта", type: .creditCard, currencyCode: "RUB")
        let loan = SpendingCategory(id: "loan", name: "Кредит", type: .expense)

        let created = try await makeSUT(accounts: [debit, credit], categories: [loan])
            .createDraft(
                noteText: "перевод 2000 с Дебетовая Карта на Кредитная карта",
                overrides: .init(transactionType: .transfer)
            )

        XCTAssertEqual(created.type, .transfer)
        XCTAssertEqual(created.fromAmount, 2000)
        XCTAssertEqual(created.fromAccountId, "debit")
        XCTAssertEqual(created.toAccountId, "credit")
        XCTAssertNil(created.categoryId)
    }

    // MARK: - Same interpreter as the voice sheet

    func testCreateDraft_usesInterpreterResult_dateTagsAndTypeIncluded() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let salary = SpendingCategory(id: "salary", name: "Salary", type: .income)
        let yesterday = Date(timeIntervalSince1970: 1_700_000_000)
        let interpreter = StubInterpreter(result: VoiceTransactionInterpretation(
            type: .income,
            amount: 1200,
            toAmount: nil,
            accountId: "card",
            toAccountId: nil,
            categoryId: "salary",
            date: yesterday,
            tags: ["work"],
            transcript: "got my salary yesterday",
            parser: .llm
        ))

        let draft = try await makeSUT(accounts: [card], categories: [salary], interpreter: interpreter).creator
            .makeDraft(noteText: "got my salary yesterday", locale: Locale(identifier: "en"), id: "entry-1")

        XCTAssertEqual(draft.transaction.id, "entry-1")
        XCTAssertEqual(draft.transaction.type, .income)
        XCTAssertEqual(draft.transaction.toAmount, 1200)
        XCTAssertEqual(draft.transaction.toAccountId, "card")
        XCTAssertEqual(draft.transaction.date, yesterday)
        XCTAssertEqual(draft.transaction.tags, ["work"])
        XCTAssertTrue(draft.transaction.isDraft)
        XCTAssertEqual(draft.parser, .llm)
    }

    func testCreateDraft_normalizesInterpretedTags() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let interpreter = StubInterpreter(result: VoiceTransactionInterpretation(
            type: .expense,
            amount: 5,
            toAmount: nil,
            accountId: "card",
            toAccountId: nil,
            categoryId: nil,
            date: nil,
            tags: [" Work", "work", "Trip\n"],
            transcript: "five for work",
            parser: .llm
        ))

        let draft = try await makeSUT(accounts: [card], categories: [], interpreter: interpreter).creator
            .makeDraft(noteText: "five for work", locale: Locale(identifier: "en"), id: "entry-1")

        XCTAssertEqual(draft.transaction.tags, ["work", "trip"])
    }

    func testCreateDraft_overridesWinOverInterpreter() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let cash = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")
        let interpreter = StubInterpreter(result: VoiceTransactionInterpretation(
            type: .income,
            amount: 10,
            toAmount: nil,
            accountId: "card",
            toAccountId: nil,
            categoryId: nil,
            date: nil,
            tags: [],
            transcript: "ten",
            parser: .llm
        ))
        let overrides = VoiceTransactionDraftCreator.Overrides(
            amount: 25,
            accountName: "cash",
            transactionType: .expense
        )

        let created = try await makeSUT(accounts: [card, cash], categories: [], interpreter: interpreter)
            .createDraft(noteText: "ten", overrides: overrides)

        XCTAssertEqual(created.type, .expense)
        XCTAssertEqual(created.fromAmount, 25)
        XCTAssertEqual(created.fromAccountId, "cash")
    }

    func testCreateDraft_summaryNamesAmountCategoryAndAccount() async throws {
        let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
        let groceries = SpendingCategory(id: "groceries", name: "Groceries", type: .expense)

        let draft = try await makeSUT(accounts: [card], categories: [groceries]).creator
            .makeDraft(noteText: "spent 20 on groceries", locale: Locale(identifier: "en"))

        XCTAssertEqual(draft.summary.category, "Groceries")
        XCTAssertEqual(draft.summary.accounts, "Card")
        XCTAssertNotNil(draft.summary.amount)
        XCTAssertTrue(draft.summary.text.hasSuffix(" · Groceries · Card"))
    }
}

// MARK: - Private Methods

private extension VoiceTransactionDraftCreatorTests {

    func makeSUT(
        accounts: [Account],
        categories: [SpendingCategory],
        defaultAccount: Account? = nil,
        tags: [String] = [],
        interpreter: any VoiceTransactionInterpreting = RegexVoiceInterpreter()
    ) -> CreatorSUT {
        let deps = StubCreatorDeps(
            getAccountsUseCase: MockGetAccountsUseCase(result: accounts),
            getCategoriesUseCase: MockGetCategoriesUseCase(result: categories),
            getTagsUseCase: MockGetTagsUseCase(result: tags),
            getDefaultAccountUseCase: MockGetDefaultAccountUseCase(result: defaultAccount ?? accounts.first),
            voiceInterpreter: interpreter
        )
        return CreatorSUT(creator: VoiceTransactionDraftCreator(deps: deps))
    }
}

/// Returns the saved transaction, which most tests check.
private struct CreatorSUT {
    let creator: VoiceTransactionDraftCreator

    func createDraft(
        noteText: String,
        overrides: VoiceTransactionDraftCreator.Overrides = .init()
    ) async throws -> Transaction {
        try await creator.makeDraft(
            noteText: noteText,
            overrides: overrides,
            locale: Locale(identifier: "en")
        ).transaction
    }
}

private struct StubCreatorDeps: VoiceTransactionDraftCreatorDeps {
    let getAccountsUseCase: GetAccountsUseCase
    let getCategoriesUseCase: GetCategoriesUseCase
    let getTagsUseCase: GetTagsUseCase
    let getDefaultAccountUseCase: GetDefaultAccountUseCase
    let voiceInterpreter: any VoiceTransactionInterpreting
}

// MARK: - Mocks

private struct MockGetAccountsUseCase: GetAccountsUseCase {
    let result: [Account]
    func execute() async throws -> [Account] { result }
}

private struct MockGetCategoriesUseCase: GetCategoriesUseCase {
    let result: [SpendingCategory]
    func execute() async throws -> [SpendingCategory] { result }
}

private struct MockGetTagsUseCase: GetTagsUseCase {
    let result: [String]
    func execute() async throws -> [TagUsage] { result.map { TagUsage(name: $0, count: 1) } }
}

private struct MockGetDefaultAccountUseCase: GetDefaultAccountUseCase {
    let result: Account?
    func execute() async throws -> Account? { result }
}

private struct StubInterpreter: VoiceTransactionInterpreting {
    let result: VoiceTransactionInterpretation

    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async -> VoiceTransactionInterpretation {
        result
    }
}


// MARK: - Async XCTest helpers

private func XCTAssertThrowsErrorAsync(
    _ expression: @escaping () async throws -> Void,
    errorHandler: (Error) -> Void,
    file: StaticString = #filePath,
    line: UInt = #line
) async {
    do {
        try await expression()
        XCTFail("Expected error to be thrown", file: file, line: line)
    } catch {
        errorHandler(error)
    }
}
