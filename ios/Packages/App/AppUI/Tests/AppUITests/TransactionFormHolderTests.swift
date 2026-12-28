import CoreDomain
import CoreUI
import Observation
import SwiftUI
import TransactionsApi
import UIKit
import XCTest
@testable import AppUI

/// A sheet shows one form for as long as it is presented: its view and the router's context come from
/// one factory call, made once. Each destination opens its own form.
@MainActor
final class TransactionFormHolderTests: XCTestCase {
    func testReRenderingTheHostDoesNotBuildTheFormAgain() {
        let factory = FactoryStub()
        let renders = RenderCounter()
        let controller = UIHostingController(rootView: HostProbe(renders: renders, factory: factory))
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        XCTAssertEqual(factory.calls, ["edit:tx-1"])

        for _ in 0..<3 {
            renders.count += 1
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            controller.view.layoutIfNeeded()
        }

        XCTAssertEqual(factory.calls, ["edit:tx-1"], "The sheet's host re-rendered; the form must stay the one it built")
        window.isHidden = true
    }

    func testEachDestinationOpensItsForm() {
        let prefill = AddTransactionPrefill(notes: "Coffee")
        let cases: [(TransactionFormDestination, String)] = [
            (.add(prefill: prefill), "add:Coffee"),
            (.add(prefill: nil), "add:"),
            (.edit(id: "a"), "edit:a"),
            (.editDraft(id: "b"), "editDraft:b"),
            (.copy(id: "c"), "copy:c"),
            (.editGroup(id: "d"), "edit:d"),
        ]

        for (destination, expected) in cases {
            let factory = FactoryStub()
            _ = TransactionFormHolder.build(destination: destination, factory: factory)
            XCTAssertEqual(factory.calls, [expected])
        }
    }
}

// MARK: - Doubles

@MainActor
@Observable
private final class RenderCounter {
    var count = 0
}

/// A parent that re-renders (its text changes) around the host, like `AppSheet` does.
private struct HostProbe: View {
    @Bindable var renders: RenderCounter
    let factory: TransactionsViewsFactory
    @State private var path = NavigationPath()

    var body: some View {
        VStack {
            Text("\(renders.count)")
            TransactionFormHost(
                destination: .edit(id: "tx-1"),
                path: $path,
                transactionsViewsFactory: factory
            )
        }
    }
}

private final class FactoryStub: TransactionsViewsFactory {
    private(set) var calls: [String] = []

    func buildTransactionsListView() -> AnyView { AnyView(EmptyView()) }

    func buildTransactionsListView(categoryIds: Set<String>?, initialSelectedPeriod: SelectedPeriod?) -> AnyView {
        AnyView(EmptyView())
    }

    func buildTransactionsListView(accountId: String) -> AnyView { AnyView(EmptyView()) }

    @MainActor
    func buildAddTransactionView() -> TransactionFormViewResult { record("add:") }

    @MainActor
    func buildAddTransactionView(prefill: AddTransactionPrefill) -> TransactionFormViewResult {
        record("add:\(prefill.notes ?? "")")
    }

    @MainActor
    func buildEditTransactionView(transactionId: String) -> TransactionFormViewResult {
        record("edit:\(transactionId)")
    }

    @MainActor
    func buildEditDraftTransactionView(transactionId: String) -> TransactionFormViewResult {
        record("editDraft:\(transactionId)")
    }

    @MainActor
    func buildCopyTransactionView(copyFromTransactionId: String) -> TransactionFormViewResult {
        record("copy:\(copyFromTransactionId)")
    }
}

// MARK: - Private Methods

private extension FactoryStub {
    @MainActor
    func record(_ call: String) -> TransactionFormViewResult {
        calls.append(call)
        return TransactionFormViewResult(view: AnyView(EmptyView()), context: ContextStub())
    }
}

private final class ContextStub: TransactionFormContext {
    var currentTransactionType: TransactionType { .expense }
    var newCategoryShortcutType: CategoryType { .expense }
    func setCategory(categoryId: String?) {}
    func setFromAccountId(accountId: String?) {}
    func setToAccountId(accountId: String?) {}
    func beginSplit() {}
}
