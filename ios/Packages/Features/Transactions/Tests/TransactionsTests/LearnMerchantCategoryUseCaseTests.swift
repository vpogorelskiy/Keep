import Combine
import CoreDomain
import Foundation
@testable import Transactions
import TransactionsApi
import XCTest

final class LearnMerchantCategoryUseCaseTests: XCTestCase {
    override func setUp() {
        super.setUp()
        repository = FakeMerchantCategoryRepository()
        sut = LearnMerchantCategoryUseCaseImpl(repository: repository)
    }

    func testNewMerchant_ProposesTheCategory() async throws {
        let proposal = try await sut.proposal(merchant: "Lidl", categoryId: "groceries")

        XCTAssertEqual(proposal, MerchantCategoryProposal(merchant: "Lidl", categoryId: "groceries", currentCategoryId: nil))
    }

    func testMerchantWithAnotherCategory_ProposesTheChange() async throws {
        repository.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "household"))]

        let proposal = try await sut.proposal(merchant: "LIDL ", categoryId: "groceries")

        XCTAssertEqual(proposal?.currentCategoryId, "household", "found under the merchant's key")
        XCTAssertEqual(proposal?.categoryId, "groceries")
    }

    func testMerchantWithThatCategory_ProposesNothing() async throws {
        repository.stored = [try XCTUnwrap(MerchantCategory(merchant: "Lidl", categoryId: "groceries"))]

        let proposal = try await sut.proposal(merchant: "Lidl", categoryId: "groceries")

        XCTAssertNil(proposal)
    }

    func testEmptyMerchantOrCategory_ProposesNothing() async throws {
        let emptyMerchant = try await sut.proposal(merchant: "  ", categoryId: "groceries")
        let emptyCategory = try await sut.proposal(merchant: "Lidl", categoryId: "")

        XCTAssertNil(emptyMerchant)
        XCTAssertNil(emptyCategory)
    }

    func testRemember_SavesTheMappingUnderTheMerchantAsSent() async throws {
        let proposal = MerchantCategoryProposal(merchant: "Pet Zone Sm", categoryId: "pets", currentCategoryId: nil)

        try await sut.remember(proposal)

        XCTAssertEqual(repository.saved.map(\.merchant), ["Pet Zone Sm"])
        XCTAssertEqual(repository.saved.first?.id, MerchantKey.id(for: "pet zone sm"))
    }

    func testRemember_SaveFails_Throws() async {
        repository.saveError = NSError(domain: "document", code: 1)

        do {
            try await sut.remember(MerchantCategoryProposal(merchant: "Lidl", categoryId: "groceries", currentCategoryId: nil))
            XCTFail("expected the save to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }
    }

    // MARK: - Private Variables

    private var repository: FakeMerchantCategoryRepository!
    private var sut: LearnMerchantCategoryUseCaseImpl!
}
