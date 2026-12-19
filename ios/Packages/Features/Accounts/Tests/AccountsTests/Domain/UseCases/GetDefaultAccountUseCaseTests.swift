import CoreDomain
import XCTest
@testable import Accounts

final class GetDefaultAccountUseCaseTests: XCTestCase {
    var sut: GetDefaultAccountUseCaseImpl!
    var mockGetAccountsUseCase: MockGetAccountsUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        mockGetAccountsUseCase = MockGetAccountsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        sut = GetDefaultAccountUseCaseImpl(
            getAccountsUseCase: mockGetAccountsUseCase,
            userDefaultsStorage: mockUserDefaults
        )
    }

    override func tearDown() {
        sut = nil
        mockGetAccountsUseCase = nil
        mockUserDefaults = nil
        super.tearDown()
    }

    func testExecute_ReturnsNil_WhenNoAccounts() async throws {
        mockGetAccountsUseCase.accountsToReturn = []

        let result = try await sut.execute()

        XCTAssertNil(result)
    }

    func testExecute_ReturnsStoredDefault_WhenIdMatchesAccount() async throws {
        let first = Account(id: "first", name: "Checking", type: .bankAccount, currencyCode: "USD")
        let second = Account(id: "second", name: "Savings", type: .bankAccount, currencyCode: "USD")
        mockGetAccountsUseCase.accountsToReturn = [first, second]
        mockUserDefaults.defaultAccountId = "second"

        let result = try await sut.execute()

        XCTAssertEqual(result?.id, "second")
    }

    func testExecute_ReturnsFallbackToFirst_WhenDefaultIdIsNil() async throws {
        let first = Account(id: "first", name: "Checking", type: .bankAccount, currencyCode: "USD")
        let second = Account(id: "second", name: "Savings", type: .bankAccount, currencyCode: "USD")
        mockGetAccountsUseCase.accountsToReturn = [first, second]
        mockUserDefaults.defaultAccountId = nil

        let result = try await sut.execute()

        XCTAssertEqual(result?.id, "first")
    }

    func testExecute_ReturnsFallbackToFirst_WhenDefaultIdHasNoMatchingAccount() async throws {
        let first = Account(id: "first", name: "Checking", type: .bankAccount, currencyCode: "USD")
        mockGetAccountsUseCase.accountsToReturn = [first]
        mockUserDefaults.defaultAccountId = "deleted-account-id"

        let result = try await sut.execute()

        XCTAssertEqual(result?.id, "first")
    }

    func testExecute_PropagatesError() async {
        mockGetAccountsUseCase.error = TestError.generic

        do {
            _ = try await sut.execute()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertTrue(error is TestError)
        }
    }
}
