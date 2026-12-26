import CoreDomain
import RecurringApi
import SwiftUI
import XCTest
@testable import AppUI

/// The Recurring form's host makes a holder each time it is created and keeps the first.
@MainActor
final class RecurringRuleFormHolderTests: XCTestCase {
    func testTheFormIsBuiltWhenFirstUsed_andOnlyOnce() {
        let factory = RecurringFactoryStub()

        let holder = RecurringRuleFormHolder(ruleId: "rule-1", factory: factory)

        XCTAssertEqual(factory.builtRuleIds, [], "A holder that isn't kept must not build a form")
        let first = holder.result.context
        XCTAssertTrue(holder.result.context === first)
        XCTAssertEqual(factory.builtRuleIds, ["rule-1"])
    }
}

// MARK: - Doubles

private final class RecurringFactoryStub: RecurringViewsFactory {
    private(set) var builtRuleIds: [String?] = []

    func buildRecurringRulesView() -> AnyView { AnyView(EmptyView()) }

    func buildRecurringRuleFormView(ruleId: String?) -> RecurringRuleFormViewResult {
        builtRuleIds.append(ruleId)
        return RecurringRuleFormViewResult(view: AnyView(EmptyView()), context: RecurringContextStub())
    }

    func buildRepeatSheet(
        settings: RepeatSettings?,
        startDate: Date,
        onApply: @escaping (RepeatSettings?) -> Void
    ) -> AnyView {
        AnyView(EmptyView())
    }
}

private final class RecurringContextStub: RecurringRuleFormContext {
    var categoryType: CategoryType { .expense }

    func setAccount(accountId: String) {}
    func setCategory(categoryId: String) {}
}
