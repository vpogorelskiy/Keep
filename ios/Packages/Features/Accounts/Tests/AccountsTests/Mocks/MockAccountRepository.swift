import Combine
import CoreDomain
import Foundation

final class MockAccountRepository: AccountRepository, @unchecked Sendable {
    var accountsToReturn: [Account] = []
    var accountToReturn: Account?
    var getAccountsError: Error?
    var getAccountError: Error?
    var createError: Error?
    var updateError: Error?
    var deleteError: Error?
    private(set) var deletedAccountIds: [String] = []

    private let subject = CurrentValueSubject<[Account], Never>([])

    var accountsPublisher: AnyPublisher<[Account], Never> {
        subject.eraseToAnyPublisher()
    }

    func getAccounts() async throws -> [Account] {
        if let error = getAccountsError { throw error }
        return accountsToReturn
    }

    func getAccount(id: String) async throws -> Account? {
        if let error = getAccountError { throw error }
        return accountToReturn
    }

    func createAccount(_ account: Account) async throws {
        if let error = createError { throw error }
        accountsToReturn.append(account)
        subject.send(accountsToReturn)
    }

    func createAccounts(_ accounts: [Account]) async throws {
        for account in accounts { try await createAccount(account) }
    }

    func updateAccount(_ account: Account) async throws {
        if let error = updateError { throw error }
    }

    func deleteAccount(id: String) async throws {
        if let error = deleteError { throw error }
        deletedAccountIds.append(id)
        accountsToReturn.removeAll { $0.id == id }
        subject.send(accountsToReturn)
    }

    func getTotalBalance(baseCurrency: String) async throws -> Money {
        Money(amount: 0, currencyCode: baseCurrency)
    }

    func pushAccounts(_ accounts: [Account]) {
        accountsToReturn = accounts
        subject.send(accounts)
    }
}
