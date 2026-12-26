import CoreDomain
import CoreUtilities
import FactoryKit
import Recurring
import RecurringApi
import TestSupport
import XCTest
@testable import Integration

/// What Integration hands Settings from features Settings can't import.
@MainActor
final class SettingsRegistrationsTests: XCTestCase {
    override func tearDown() {
        Container.shared.reset()
        super.tearDown()
    }

    func testRecurringRuleCount_followsTheRules_activeAndEnded() async {
        let rules = ValueBroadcast(RecurringRuleList.empty)
        Container.shared.observeRecurringRulesUseCase.register { BroadcastObserveRecurringRules(broadcast: rules) }
        var counts: [Int] = []
        // The screen's `.task`, which follows the counts.
        let following = Task {
            for await count in ContainerSettingsViewsFactoryDeps().recurringRuleCounts() {
                counts.append(count)
            }
        }
        defer { following.cancel() }
        await waitUntil { counts == [0] }

        rules.send(RecurringRuleList(active: [item("rent"), item("gym")], ended: [item("loan")]))

        await waitUntil { counts == [0, 3] }
    }
}

// MARK: - Private Methods

private extension SettingsRegistrationsTests {
    func item(_ id: String) -> RecurringRuleListItem {
        RecurringRuleListItem(
            rule: RecurringRule(
                id: id,
                scope: .private,
                type: .expense,
                amount: nil,
                accountId: "cash",
                categoryId: "food",
                description: id,
                frequency: .monthly,
                startDate: CalendarDay(Date(timeIntervalSince1970: 0), in: Calendar(identifier: .gregorian))
            ),
            status: .active,
            nextOccurrence: nil
        )
    }
}

// MARK: - Doubles

private struct BroadcastObserveRecurringRules: ObserveRecurringRulesUseCase {
    let broadcast: ValueBroadcast<RecurringRuleList>

    func execute() -> AsyncStream<RecurringRuleList> { broadcast.updates() }
}
