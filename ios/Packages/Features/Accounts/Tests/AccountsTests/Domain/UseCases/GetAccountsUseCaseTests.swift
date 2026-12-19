import CoreDomain
import XCTest
@testable import Accounts

final class GetAccountsUseCaseTests: XCTestCase {
    var sut: GetAccountsUseCaseImpl!
    var mockRepository: MockAccountRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockAccountRepository()
        sut = GetAccountsUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    func testExecute_ReturnsList() async throws {
        mockRepository.accountsToReturn = [
            Account(id: "1", name: "Cash", type: .cash, currencyCode: "USD"),
            Account(id: "2", name: "Bank", type: .bankAccount, currencyCode: "USD")
        ]

        let result = try await sut.execute()

        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result[0].id, "1")
        XCTAssertEqual(result[1].id, "2")
    }

    func testExecute_ReturnsEmptyList() async throws {
        mockRepository.accountsToReturn = []

        let result = try await sut.execute()

        XCTAssertTrue(result.isEmpty)
    }

    func testExecute_PropagatesError() async {
        mockRepository.getAccountsError = TestError.generic

        do {
            _ = try await sut.execute()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertTrue(error is TestError)
        }
    }
}
