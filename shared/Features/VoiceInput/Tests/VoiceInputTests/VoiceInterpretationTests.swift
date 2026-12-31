import Analytics
import Assets
import CoreDomain
import Foundation
@testable import VoiceInput
import XCTest

final class VoiceInterpretationTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    // MARK: - Regex

    func testRegex_selectsOnlyExistingTagsAsWholeWords() {
        let result = RegexVoiceInterpreter().interpret(
            "Coffee 4.50 with coffees for work",
            context: context(tags: ["coffee", "work", "travel", "off"])
        )

        XCTAssertEqual(result.tags, ["coffee", "work"])
    }

    func testRegex_usesFirstAmountOnly() {
        let result = RegexVoiceInterpreter().interpret("Coffee 4.50 card ending 4521", context: context())

        XCTAssertEqual(result.amount, Amount(string: "4.50"))
        XCTAssertNil(result.toAmount)
        XCTAssertEqual(result.parser, .regex)
    }

    func testRegex_transferKeepsSecondAccountAndAmount() {
        let result = RegexVoiceInterpreter().interpret("transfer 100 90 from card to savings", context: context())

        XCTAssertEqual(result.type, .transfer)
        XCTAssertEqual(result.toAmount, Amount(string: "90"))
        XCTAssertEqual(result.accountId, card.id)
        XCTAssertEqual(result.toAccountId, savings.id)
        XCTAssertNil(result.categoryId)
    }

    // MARK: - Language model output

    func testOutput_mapsNamesToIdsAndCopiesExistingTags() {
        let output = VoiceLanguageModelOutput(
            type: .expense,
            amount: "7.70",
            accountName: "card",
            categoryName: "COFFEE",
            tags: ["Work"]
        )

        let result = output.resolved(transcript: " two coffees ", context: context(tags: ["work"]))

        XCTAssertEqual(result.amount, Amount(string: "7.70"))
        XCTAssertEqual(result.accountId, card.id)
        XCTAssertEqual(result.categoryId, coffee.id)
        XCTAssertEqual(result.tags, ["work"])
        XCTAssertEqual(result.transcript, "two coffees")
        XCTAssertEqual(result.parser, .llm)
    }

    func testOutput_dropsNamesThatDontExist() {
        let output = VoiceLanguageModelOutput(
            type: .expense,
            amount: "not a number",
            accountName: "Invented Bank",
            categoryName: "Invented Category",
            tags: ["invented"]
        )

        let result = output.resolved(transcript: "x", context: context(tags: ["work"]))

        XCTAssertNil(result.amount)
        XCTAssertNil(result.accountId)
        XCTAssertNil(result.categoryId)
        XCTAssertEqual(result.tags, [])
    }

    func testOutput_amountForms() {
        let cases: [(spoken: String, expected: Amount?)] = [
            ("4,50", Amount(string: "4.50")),
            (" 7.70 ", Amount(string: "7.70")),
            ("-5", Amount(string: "5")),
            ("0", nil),
            ("0.00", nil),
            // Money has at most two decimals, so a separator before three digits is grouping.
            ("1,234.50", Amount(string: "1234.50")),
            ("100 000", Amount(string: "100000")),
            ("100.000", Amount(string: "100000")),
        ]

        for (spoken, expected) in cases {
            let output = VoiceLanguageModelOutput(amount: spoken, tags: [])
            let result = output.resolved(transcript: "x", context: context())
            XCTAssertEqual(result.amount, expected, "for \(spoken)")
        }
    }

    func testOutput_categoryDecidesExpenseOrIncome() {
        let output = VoiceLanguageModelOutput(type: .expense, categoryName: "Salary", tags: [])

        let result = output.resolved(transcript: "x", context: context())

        XCTAssertEqual(result.type, .income)
        XCTAssertEqual(result.categoryId, salary.id)
    }

    func testOutput_transferHasNoCategory() {
        let output = VoiceLanguageModelOutput(
            type: .transfer,
            accountName: "Card",
            toAccountName: "Savings",
            categoryName: "Coffee",
            tags: []
        )

        let result = output.resolved(transcript: "x", context: context())

        XCTAssertEqual(result.type, .transfer)
        XCTAssertEqual(result.toAccountId, savings.id)
        XCTAssertNil(result.categoryId)
    }

    func testOutput_expectedTransfer_keepsSecondAccountDespiteCategory() {
        let output = VoiceLanguageModelOutput(
            type: .expense,
            accountName: "Card",
            toAccountName: "Savings",
            categoryName: "Coffee",
            tags: []
        )

        let result = output.resolved(transcript: "x", context: context(expectedType: .transfer))

        XCTAssertEqual(result.type, .transfer)
        XCTAssertEqual(result.accountId, card.id)
        XCTAssertEqual(result.toAccountId, savings.id)
        XCTAssertNil(result.categoryId)
    }

    func testRegex_expectedTransfer_keepsSecondAccountWhenACategoryMatches() {
        // "coffee" matches a category, which alone would make this an expense and drop "savings".
        let result = RegexVoiceInterpreter().interpret(
            "100 from card to savings for coffee",
            context: context(expectedType: .transfer)
        )

        XCTAssertEqual(result.type, .transfer)
        XCTAssertEqual(result.accountId, card.id)
        XCTAssertEqual(result.toAccountId, savings.id)
        XCTAssertNil(result.categoryId)
    }

    func testOutput_daysAgoBecomesDate_todayAndNonsenseDont() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let context = context(now: now)

        let yesterday = VoiceLanguageModelOutput(daysAgo: 1, tags: []).resolved(
            transcript: "x", context: context, calendar: calendar
        )
        let today = VoiceLanguageModelOutput(daysAgo: 0, tags: []).resolved(
            transcript: "x", context: context, calendar: calendar
        )
        let nonsense = VoiceLanguageModelOutput(daysAgo: 5000, tags: []).resolved(
            transcript: "x", context: context, calendar: calendar
        )

        XCTAssertEqual(yesterday.date, calendar.date(byAdding: .day, value: -1, to: now))
        XCTAssertNil(today.date)
        XCTAssertNil(nonsense.date)
    }

    // MARK: - Fallback

    func testFallback_withoutModel_usesRegex() async {
        let result = await FallbackVoiceInterpreter(languageModel: nil).interpret("Coffee 5", context: context())

        XCTAssertEqual(result.parser, .regex)
    }

    func testFallback_modelDoesNotSupportLanguage_usesRegex() async {
        let model = StubLanguageModel(isAvailable: false, behaviour: .succeed)

        let result = await FallbackVoiceInterpreter(languageModel: model).interpret("Coffee 5", context: context())

        XCTAssertEqual(result.parser, .regex)
    }

    func testFallback_modelAnswers_usesModel() async {
        let model = StubLanguageModel(isAvailable: true, behaviour: .succeed)

        let result = await FallbackVoiceInterpreter(languageModel: model).interpret("Coffee 5", context: context())

        XCTAssertEqual(result.parser, .llm)
    }

    func testFallback_modelFails_usesRegex() async {
        let model = StubLanguageModel(isAvailable: true, behaviour: .fail)

        let result = await FallbackVoiceInterpreter(languageModel: model).interpret("Coffee 5", context: context())

        XCTAssertEqual(result.parser, .regex)
        XCTAssertEqual(result.amount, Amount(string: "5"))
    }

    func testFallback_modelTooSlow_usesRegexAndSaysSo() async {
        let model = StubLanguageModel(isAvailable: true, behaviour: .hang)
        let interpreter = FallbackVoiceInterpreter(languageModel: model, timeout: .milliseconds(20))

        let result = await interpreter.interpret("Coffee 5", context: context())

        XCTAssertEqual(result.parser, .regexTimeout)
    }

    // MARK: - Prefill

    func testPrefill_listsOnlyWhatVoiceRecognised() {
        let interpretation = VoiceTransactionInterpretation(
            type: .expense,
            amount: Amount(string: "4.50"),
            toAmount: nil,
            accountId: nil,
            toAccountId: nil,
            categoryId: coffee.id,
            date: nil,
            tags: ["work"],
            transcript: "Coffee 4.50",
            parser: .regex
        )

        let prefill = AddTransactionPrefill(interpretation: interpretation, defaultAccountId: "default")

        XCTAssertEqual(prefill.fromAccountId, "default")
        XCTAssertEqual(prefill.notes, Strings.VoiceInput.voiceNote("Coffee 4.50"))
        XCTAssertEqual(prefill.source, .voice(filled: [.amount, .category, .tags, .note]))
    }

    func testPrefill_nothingRecognised_stillKeepsTranscriptAndDoesntClaimAmount() {
        let interpretation = VoiceTransactionInterpretation(
            type: .income,
            amount: nil,
            toAmount: nil,
            accountId: card.id,
            toAccountId: nil,
            categoryId: nil,
            date: nil,
            tags: [],
            transcript: "got something",
            parser: .regex
        )

        let prefill = AddTransactionPrefill(interpretation: interpretation, defaultAccountId: nil)

        XCTAssertEqual(prefill.source, .voice(filled: [.type, .account, .note]))
        XCTAssertNil(prefill.fromAmount)
    }

    // MARK: - Private Variables

    private let card = Account(id: "card", name: "Card", type: .creditCard, currencyCode: "USD")
    private let savings = Account(id: "savings", name: "Savings", type: .bankAccount, currencyCode: "USD")
    private let coffee = SpendingCategory(id: "coffee", name: "Coffee", type: .expense)
    private let salary = SpendingCategory(id: "salary", name: "Salary", type: .income)
}

// MARK: - Private Methods

private extension VoiceInterpretationTests {
    func context(
        tags: [String] = [],
        now: Date = Date(),
        expectedType: TransactionType? = nil
    ) -> VoiceInterpretationContext {
        VoiceInterpretationContext(
            accounts: [card, savings],
            categories: [coffee, salary],
            tags: tags,
            locale: Locale(identifier: "en"),
            now: now,
            expectedType: expectedType
        )
    }
}

// MARK: - Mocks

private struct StubLanguageModel: VoiceLanguageModelInterpreting {
    enum Behaviour {
        case succeed
        case fail
        case hang
    }

    private struct Failure: Error {}

    let isAvailable: Bool
    let behaviour: Behaviour

    func isAvailable(for locale: Locale) -> Bool {
        isAvailable
    }

    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async throws -> VoiceTransactionInterpretation {
        switch behaviour {
        case .succeed:
            return VoiceLanguageModelOutput(tags: []).resolved(transcript: transcript, context: context)
        case .fail:
            throw Failure()
        case .hang:
            try await Task.sleep(for: .seconds(60))
            throw Failure()
        }
    }
}
