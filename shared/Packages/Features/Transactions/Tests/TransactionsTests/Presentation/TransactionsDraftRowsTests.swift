import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import TestSupport
import XCTest
@testable import Transactions

/// Rows of the Drafts section: where a draft comes from (↻ recurring, mic Siri, layers
/// Apple Pay), Any amount, and Skip on recurring drafts.
@MainActor
final class TransactionsDraftRowsTests: XCTestCase {
    // MARK: - Public Variables

    var sut: TransactionsViewModel!
    var activation: Task<Void, Never>?
    var deps: StubTransactionsViewModelDeps!

    var drafts: MockDraftStore { deps.drafts }
    var rules: MockGetRecurringRulesUseCase { deps.rules }

    // MARK: - Public Methods

    override func setUp() async throws {
        deps = StubTransactionsViewModelDeps()
        deps.accounts.accounts = [
            Account(id: "account-1", name: "Cash", type: .cash, currencyCode: "USD", icon: "banknote", color: "#FF0000")
        ]
        deps.categories.categories = [SpendingCategory(id: "food", name: "Food & Drink", parentCategoryId: nil, icon: "salad")]
        deps.currencies.currencies = [Currency(id: "USD", name: "US Dollar", symbol: "$", country: "US", exchangeRate: 1)]
        let model = TransactionsViewModel(deps: deps)
        sut = model
        activation = Task { await model.activate() }
    }

    override func tearDown() async throws {
        activation?.cancel()
        activation = nil
        sut = nil
        deps = nil
    }

    // MARK: - Recurring drafts

    func testRecurringDraft_RepeatGlyph_FrequencyAndCategory_AndSkip() async throws {
        rules.rules = [rule(id: "rule-1", frequency: .weekly)]
        addDraft(id: "d1", amount: 12, categoryId: "food", recurrence: "rule-1")

        let row = try await loadedRow("d1")

        XCTAssertEqual(row.subtitleGlyph, MoneyRow.Glyph(
            icon: Icons.Transactions.repeat,
            accessibilityLabel: Strings.Transactions.draftRepeats
        ))
        XCTAssertEqual(row.listSubtitle, "Weekly \u{00B7} Food & Drink")
        XCTAssertEqual(row.categoryIcon, "salad", "the catalogue icon stays")
        XCTAssertTrue(row.isRecurringDraft, "the trailing swipe reads Skip")
        XCTAssertFalse(row.isAnyAmount)
    }

    func testRecurringDraft_EveryTwoMonths() async throws {
        rules.rules = [rule(id: "rule-1", frequency: .monthly, interval: 2)]
        addDraft(id: "d1", amount: 12, categoryId: "food", recurrence: "rule-1")

        let row = try await loadedRow("d1")

        XCTAssertEqual(row.listSubtitle, "Every 2 months \u{00B7} Food & Drink")
    }

    func testRecurringDraft_RuleGone_GlyphAndCategoryOnly() async throws {
        addDraft(id: "d1", amount: 12, categoryId: "food", recurrence: "deleted-rule")

        let row = try await loadedRow("d1")

        XCTAssertEqual(row.listSubtitle, "Food & Drink")
        XCTAssertEqual(row.subtitleGlyph?.icon, Icons.Transactions.repeat)
        XCTAssertTrue(row.isRecurringDraft)
    }

    func testRecurringDraft_RulesCantBeRead_ShowsItLikeAGoneRule_AndTracksIt() async throws {
        let recorder = deps.recorder
        rules.error = MockRepeatError.failed
        addDraft(id: "d1", amount: 12, categoryId: "food", recurrence: "rule-1")

        let row = try await loadedRow("d1")

        XCTAssertEqual(row.listSubtitle, "Food & Drink")
        XCTAssertEqual(recorder.errors.count, 1)
        XCTAssertTrue(recorder.eventNames.contains("error_occurred"))
    }

    func testRecurringDraft_AnyAmount() async throws {
        rules.rules = [rule(id: "rule-1", frequency: .monthly)]
        addDraft(id: "d1", amount: 0, categoryId: "food", recurrence: "rule-1")

        let row = try await loadedRow("d1")

        XCTAssertTrue(row.isAnyAmount)
    }

    // MARK: - Apple Pay drafts

    func testApplePayDraft_WithCard_LayersGlyph_KeepsAccountAndCategoryIcon() async throws {
        addDraft(id: "a1", amount: 5.8, categoryId: "food")
        drafts.walletCards["a1"] = "DebitMastercard"

        let row = try await loadedRow("a1")

        XCTAssertEqual(row.subtitleGlyph, MoneyRow.Glyph(
            icon: "square.2.layers.3d.fill",
            accessibilityLabel: "From Apple Pay"
        ))
        XCTAssertEqual(row.categoryIcon, "salad")
        XCTAssertFalse(row.isRecurringDraft)
        XCTAssertFalse(row.hidesAmount)
    }

    func testApplePayDraft_MerchantOnly_WithoutCategory_LayersInTheIcon() async throws {
        addDraft(id: "a1", amount: 5.8, categoryId: nil)
        drafts.walletMerchants["a1"] = "Green Market"

        let row = try await loadedRow("a1")

        XCTAssertEqual(row.subtitleGlyph?.icon, Icons.Transactions.applePayDraft)
        XCTAssertEqual(row.categoryIcon, Icons.Transactions.applePayDraft)
    }

    // MARK: - Siri drafts

    func testSiriDraft_MicGlyphAndSpokenText_DeleteNotSkip() async throws {
        addDraft(id: "s1", amount: 4.5, categoryId: "food")
        drafts.spokenTexts["s1"] = "coffee four fifty"

        let row = try await loadedRow("s1")

        XCTAssertEqual(row.subtitleGlyph, MoneyRow.Glyph(
            icon: Icons.Transactions.siriDraft,
            accessibilityLabel: Strings.Transactions.draftFromSiri
        ))
        XCTAssertEqual(row.listSubtitle, "coffee four fifty")
        XCTAssertEqual(row.categoryIcon, "salad")
        XCTAssertFalse(row.isRecurringDraft)
        XCTAssertFalse(row.isAnyAmount)
        XCTAssertNil(row.spokenTitle, "an interpreted draft keeps its own title")
        XCTAssertFalse(row.hidesAmount)
    }

    func testSiriDraft_Interpreting_WithoutCategory_GreyMicInTheIcon() async throws {
        addDraft(id: "s1", amount: 0, categoryId: nil)
        drafts.spokenTexts["s1"] = "lunch twelve"
        drafts.pendingInterpretationIds = ["s1"]

        let row = try await loadedRow("s1")

        XCTAssertEqual(row.listSubtitle, Strings.Transactions.draftInterpreting)
        XCTAssertEqual(row.categoryIcon, Icons.Transactions.siriDraft)
        XCTAssertFalse(row.isAnyAmount, "only recurring drafts say Any amount")
    }

    func testSiriDraft_Interpreting_WithoutAccount_IsListedWithQuotedTitleAndNoAmount() async throws {
        addDraft(id: "s1", amount: 0, categoryId: nil, accountId: "")
        drafts.spokenTexts["s1"] = "taxi to the airport"
        drafts.pendingInterpretationIds = ["s1"]

        let row = try await loadedRow("s1")

        XCTAssertEqual(row.displayTitle, Strings.Transactions.draftSpokenText("taxi to the airport"))
        XCTAssertEqual(row.displayTitle, "\u{201C}taxi to the airport\u{201D}")
        XCTAssertEqual(row.subtitleGlyph?.icon, Icons.Transactions.siriDraft)
        XCTAssertEqual(row.listSubtitle, Strings.Transactions.draftInterpreting)
        XCTAssertEqual(row.categoryIcon, Icons.Transactions.siriDraft)
        XCTAssertTrue(row.hidesAmount, "no amount column instead of −$0.00")
    }

    func testSiriDraft_Interpreting_WithoutSpokenText_KeepsTheTypeAsTitle() async throws {
        addDraft(id: "s1", amount: 0, categoryId: nil, accountId: "")
        drafts.spokenTexts["s1"] = "  "
        drafts.pendingInterpretationIds = ["s1"]

        let row = try await loadedRow("s1")

        XCTAssertNil(row.spokenTitle)
        XCTAssertEqual(row.displayTitle, Strings.Common.typeName(TransactionType.expense.rawValue))
        XCTAssertTrue(row.hidesAmount)
    }

    func testDraft_AccountNotKnown_IsListedWithoutAmount() async throws {
        addDraft(id: "s1", amount: 4.5, categoryId: "food", accountId: "deleted-account")
        drafts.spokenTexts["s1"] = "coffee four fifty"

        let row = try await loadedRow("s1")

        XCTAssertEqual(row.listSubtitle, "coffee four fifty")
        XCTAssertNil(row.spokenTitle)
        XCTAssertTrue(row.hidesAmount, "no currency to show the amount in")
    }

    func testConfirmDraft_InterpretingWithoutAccount_OpensEditInsteadOfSaving() async throws {
        addDraft(id: "s1", amount: 0, categoryId: nil, accountId: "")
        drafts.spokenTexts["s1"] = "taxi to the airport"
        drafts.pendingInterpretationIds = ["s1"]
        _ = try await loadedRow("s1")

        let result = await sut.confirmDraft(id: "s1")

        XCTAssertEqual(result, .needsEditing(id: "s1"))
        XCTAssertTrue(drafts.confirmed.isEmpty)
    }

    func testSiriOnly_DoesNotReadRules() async throws {
        rules.error = MockRepeatError.failed
        addDraft(id: "s1", amount: 4.5, categoryId: "food")

        _ = try await loadedRow("s1")

        XCTAssertNotNil(sut.draftSection)
    }
}

// MARK: - Private Methods

private extension TransactionsDraftRowsTests {
    func addDraft(
        id: String,
        amount: Amount,
        categoryId: String?,
        accountId: String = "account-1",
        recurrence ruleId: String? = nil
    ) {
        drafts.drafts.append(Transaction(
            id: id,
            type: .expense,
            fromAmount: amount,
            fromAccountId: accountId,
            categoryId: categoryId,
            date: Date(),
            isDraft: true
        ))
        if let ruleId, let day = CalendarDay(year: 2026, month: 11, day: 16) {
            drafts.recurrences[id] = RecurrenceReference(ruleId: ruleId, occurrenceDay: day)
        }
    }

    func rule(
        id: String,
        frequency: RecurrenceFrequency,
        interval: Int = 1
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: .private,
            type: .expense,
            amount: 12,
            accountId: "account-1",
            categoryId: "food",
            description: "Lunch",
            frequency: frequency,
            interval: interval,
            startDate: CalendarDay(year: 2026, month: 11, day: 16) ?? CalendarDay(Date(), in: .current)
        )
    }

    func loadedRow(_ id: String) async throws -> TransactionRowViewModel {
        await waitUntil { self.sut.draftSection?.rowViewModels.contains { $0.id == id } == true }
        return try XCTUnwrap(sut.draftSection?.rowViewModels.first { $0.id == id })
    }
}
