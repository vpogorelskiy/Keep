import Assets
import CoreDomain
import Foundation
import VoiceInput
import XCTest

@MainActor
final class SiriVoicePromptsTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() async throws {
        suiteName = "SiriVoicePromptsTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testFirstPrompts_includeExample_thenShortQuestionOnly() {
        let prompts = SiriVoicePrompts(defaults: defaults, fullPromptLimit: 3)

        let shown = (0..<4).map { _ in prompts.takePrompt(for: .expense) }

        let full = Strings.VoiceInput.siriPromptWithExample(
            question: Strings.VoiceInput.siriPromptExpense,
            example: Strings.VoiceInput.siriPromptExampleExpense
        )
        XCTAssertEqual(shown, [full, full, full, Strings.VoiceInput.siriPromptExpense])
    }

    func testCountIsSharedByAllShortcuts_andSurvivesNewInstances() {
        let first = SiriVoicePrompts(defaults: defaults, fullPromptLimit: 2)
        _ = first.takePrompt(for: .income)
        _ = first.takePrompt(for: .transfer)

        let later = SiriVoicePrompts(defaults: defaults, fullPromptLimit: 2)

        XCTAssertEqual(later.takePrompt(for: nil), Strings.VoiceInput.siriPromptAny)
    }

    func testEachTypeHasItsOwnQuestionAndExample() {
        let prompts = SiriVoicePrompts(defaults: defaults, fullPromptLimit: 10)

        XCTAssertEqual(
            prompts.takePrompt(for: .income),
            Strings.VoiceInput.siriPromptWithExample(
                question: Strings.VoiceInput.siriPromptIncome,
                example: Strings.VoiceInput.siriPromptExampleIncome
            )
        )
        XCTAssertEqual(
            prompts.takePrompt(for: .transfer),
            Strings.VoiceInput.siriPromptWithExample(
                question: Strings.VoiceInput.siriPromptTransfer,
                example: Strings.VoiceInput.siriPromptExampleTransfer
            )
        )
        XCTAssertEqual(
            prompts.takePrompt(for: nil),
            Strings.VoiceInput.siriPromptWithExample(
                question: Strings.VoiceInput.siriPromptAny,
                example: Strings.VoiceInput.siriPromptExampleExpense
            )
        )
    }
}
