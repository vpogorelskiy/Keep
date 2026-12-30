import AccountsApi
import CoreDomain
import XCTest
@testable import Accounts

final class CreateAccountUseCaseTests: XCTestCase {
    var sut: CreateAccountUseCaseImpl!
    var mockRepository: MockAccountRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockAccountRepository()
        sut = CreateAccountUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    func testExecute_Success_DelegatesToRepository() async throws {
        let account = Account(id: "1", name: "Wallet", type: .cash, currencyCode: "USD", initialBalance: 100)

        try await sut.execute(account: account)

        XCTAssertEqual(mockRepository.accountsToReturn.count, 1)
        XCTAssertEqual(mockRepository.accountsToReturn[0].id, "1")
    }

    func testExecute_ThrowsInvalidName_WhenNameIsEmpty() async {
        let account = Account(id: "1", name: "", type: .cash, currencyCode: "USD")

        do {
            try await sut.execute(account: account)
            XCTFail("Expected AccountError.invalidName")
        } catch let error as AccountError {
            XCTAssertEqual(error, .invalidName)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExecute_ThrowsInvalidBalance_WhenBalanceIsNegative() async {
        let account = Account(id: "1", name: "Wallet", type: .cash, currencyCode: "USD", initialBalance: -50)

        do {
            try await sut.execute(account: account)
            XCTFail("Expected AccountError.invalidBalance")
        } catch let error as AccountError {
            XCTAssertEqual(error, .invalidBalance)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExecute_PropagatesRepositoryError() async {
        mockRepository.createError = TestError.generic
        let account = Account(id: "1", name: "Wallet", type: .cash, currencyCode: "USD")

        do {
            try await sut.execute(account: account)
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertTrue(error is TestError)
        }
    }
}
