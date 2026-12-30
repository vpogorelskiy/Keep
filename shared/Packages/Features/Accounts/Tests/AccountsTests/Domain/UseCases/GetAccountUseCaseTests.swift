import CoreDomain
import XCTest
@testable import Accounts

final class GetAccountUseCaseTests: XCTestCase {
    var sut: GetAccountUseCaseImpl!
    var mockRepository: MockAccountRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockAccountRepository()
        sut = GetAccountUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    func testExecute_ReturnsAccount() async throws {
        let account = Account(id: "abc", name: "Savings", type: .bankAccount, currencyCode: "USD")
        mockRepository.accountToReturn = account

        let result = try await sut.execute(id: "abc")

        XCTAssertEqual(result?.id, "abc")
        XCTAssertEqual(result?.name, "Savings")
    }

    func testExecute_ReturnsNilWhenNotFound() async throws {
        mockRepository.accountToReturn = nil

        let result = try await sut.execute(id: "unknown")

        XCTAssertNil(result)
    }

    func testExecute_PropagatesError() async {
        mockRepository.getAccountError = TestError.generic

        do {
            _ = try await sut.execute(id: "any")
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertTrue(error is TestError)
        }
    }
}
