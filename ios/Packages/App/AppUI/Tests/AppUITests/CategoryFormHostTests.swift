import CategoriesApi
import CoreDomain
import IconPickerApi
import Observation
import SwiftUI
import UIKit
import XCTest
@testable import AppUI

/// The category form's view and the router's context stay the pair of one factory call while the form is up.
@MainActor
final class CategoryFormHostTests: XCTestCase {
    func testCreatingTheHostAgain_KeepsTheFirstForm() {
        let factory = CategoryFactoryStub()
        let renders = HostRenderCounter()
        let shown = ShownContexts()
        let controller = UIHostingController(rootView: HostProbe(renders: renders, factory: factory, shown: shown))
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()

        for _ in 0..<3 {
            renders.count += 1
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            controller.view.layoutIfNeeded()
        }

        XCTAssertGreaterThan(factory.contexts.count, 1, "The host was created again")
        XCTAssertFalse(shown.contexts.isEmpty)
        XCTAssertTrue(shown.contexts.allSatisfy { $0 === factory.contexts.first })
        window.isHidden = true
    }
}

// MARK: - Doubles

@MainActor
@Observable
private final class HostRenderCounter {
    var count = 0
}

private final class ShownContexts {
    var contexts: [CategoryFormContext] = []
}

/// A parent that re-renders (its text changes) around the host, like the stack around a destination does.
private struct HostProbe: View {
    @Bindable var renders: HostRenderCounter
    let factory: CategoriesViewsFactory
    let shown: ShownContexts

    var body: some View {
        VStack {
            Text("\(renders.count)")
            CategoryFormHost(destination: .edit(id: "c-1"), categoriesViewsFactory: factory) { form in
                let _ = shown.contexts.append(form.context)
                form.view
            }
        }
    }
}

private final class CategoryFactoryStub: CategoriesViewsFactory {
    /// One per built form, in order.
    private(set) var contexts: [CategoryFormContext] = []

    func buildCategoriesListView() -> AnyView { AnyView(EmptyView()) }

    func buildAddCategoryView(prefillType: CategoryType) -> CategoryFormViewResult { makeForm() }

    func buildEditCategoryView(categoryId: String) -> CategoryFormViewResult { makeForm() }

    func buildParentCategoryPicker(
        configuration: ParentCategoryPickerConfiguration,
        onSelect: @escaping (String?) -> Void
    ) -> AnyView {
        AnyView(EmptyView())
    }

    func buildCategorySelectionView(filteredBy: CategoryType?, newCategoryShortcutType: CategoryType) -> AnyView {
        AnyView(EmptyView())
    }
}

// MARK: - Private Methods

private extension CategoryFactoryStub {
    func makeForm() -> CategoryFormViewResult {
        let context = CategoryContextStub()
        contexts.append(context)
        return CategoryFormViewResult(view: AnyView(EmptyView()), context: context)
    }
}

private final class CategoryContextStub: CategoryFormContext {
    var selectedIconId: String { "" }
    var newCategoryShortcutType: CategoryType { .expense }
    var parentPickerConfiguration: ParentCategoryPickerConfiguration {
        ParentCategoryPickerConfiguration(categories: [], selectedId: nil, type: .expense)
    }

    func setSelectedParentCategoryId(_ id: String?) {}
    func setSelectedIcon(_ id: String) {}

    func iconPickerRequest(recentIconIds: [String]) -> IconPickerRequest {
        preconditionFailure("The host never opens the icon picker")
    }
}
