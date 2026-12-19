import CoreUI
import XCTest

/// The "Icon Picker" Penpot boards, captured in light and dark by the screenshot lane.
final class IconPickerScreenshotTests: BaseScreenshotTest {
    func test_default() {
        openPickerForGroceries()
        capture("Default")
    }

    func test_selected() {
        openPickerForGroceries()
        tapElement(UITestIdentifiers.IconPicker.tile("grocery-bag"))
        capture("Selected")
    }

    func test_search() {
        openPickerForGroceries()
        let field = waitFor(UITestIdentifiers.IconPicker.searchField)
        field.tap()
        field.typeText("car")
        _ = waitFor(UITestIdentifiers.IconPicker.resultsHeader)
        capture("Search")
    }
}

// MARK: - Private Methods

private extension IconPickerScreenshotTests {
    func openPickerForGroceries() {
        // UserDefaults reads launch arguments, so the mockup's Recently used row needs no fixture.
        launch(fixture: "demo", extraArguments: ["-recentIcons", Constants.recentIcons])
        openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        tapElement(UITestIdentifiers.Categories.row(name: "Groceries"))
        tapElement(UITestIdentifiers.Categories.iconRow)
        _ = waitFor(UITestIdentifiers.IconPicker.confirmButton)
    }

    enum Constants {
        static let recentIcons = "(\"coffee\",\"hamburger\",\"gas-station\",\"pill\",\"house\")"
    }
}
