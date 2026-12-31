import AccountsApi
import CoreDomain
import CoreUtilities
import Icons
import TestSupport
import XCTest
@testable import Accounts

@MainActor
final class AddAccountViewModelTests: XCTestCase {
    var mockCreateAccount: MockCreateAccountUseCase!
    var mockGetAccount: MockGetAccountUseCase!
    var mockGetAccounts: MockGetAccountsUseCase!
    var mockUserDefaults: MockUserDefaultsStorage!
    var mockDeleteAccount: MockDeleteAccountUseCase!
    var mockAnalytics: MockAnalyticsService!
    var mockRecordIconUsage: MockRecordIconUsageUseCase!

    override func setUp() async throws {
        try await super.setUp()
        mockCreateAccount = MockCreateAccountUseCase()
        mockGetAccount = MockGetAccountUseCase()
        mockGetAccounts = MockGetAccountsUseCase()
        mockUserDefaults = MockUserDefaultsStorage()
        mockUserDefaults.defaultCurrencyId = "USD"
        mockDeleteAccount = MockDeleteAccountUseCase()
        mockAnalytics = MockAnalyticsService()
        mockRecordIconUsage = MockRecordIconUsageUseCase()
    }

    override func tearDown() async throws {
        mockCreateAccount = nil
        mockGetAccount = nil
        mockGetAccounts = nil
        mockUserDefaults = nil
        mockDeleteAccount = nil
        mockAnalytics = nil
        mockRecordIconUsage = nil
        try await super.tearDown()
    }

    // MARK: - Create Mode

    func testCreateMode_InitialState_IsEditing_IsDefaultFalse() {
        let sut = makeStartedSUT()

        XCTAssertEqual(sut.state, .editing)
        XCTAssertFalse(sut.isDefault)
        XCTAssertFalse(sut.isDefaultLocked)
    }

    func testCreateMode_IsDefaultLocked_WhenNoExistingAccounts() async throws {
        mockGetAccounts.accountsToReturn = []
        let sut = makeStartedSUT()

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(sut.isDefault)
        XCTAssertTrue(sut.isDefaultLocked)
    }

    func testCreateMode_IsDefaultNotLocked_WhenAccountsExist() async throws {
        mockGetAccounts.accountsToReturn = [
            Account(id: "existing", name: "Existing", type: .cash, currencyCode: "USD")
        ]
        let sut = makeStartedSUT()

        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertFalse(sut.isDefault)
        XCTAssertFalse(sut.isDefaultLocked)
    }

    // MARK: - One-time load

    func testStartAgainKeepsWhatTheUserEntered() async {
        let account = Account(id: "acc-1", name: "My Bank", type: .bankAccount, currencyCode: "EUR")
        mockGetAccount.accountToReturn = account
        let sut = makeStartedSUT(accountId: "acc-1")
        await waitUntil { sut.loadedAccount != nil }
        sut.name = "Renamed"
        sut.setCurrencyCode("CHF")

        sut.start() // The currency picker closed, so the screen's `.task` runs again.

        // Nothing to wait for: give a second load time to overwrite the fields if it were going to.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(sut.name, "Renamed")
        XCTAssertEqual(sut.currencyCode, "CHF")
    }

    // MARK: - Edit Mode

    func testEditMode_LoadsAccountFields() async throws {
        let account = Account(
            id: "acc-1",
            name: "My Bank",
            type: .bankAccount,
            currencyCode: "EUR",
            initialBalance: 500,
            isIncludedInTotal: false
        )
        mockGetAccount.accountToReturn = account
        mockGetAccounts.accountsToReturn = [account]

        let sut = makeStartedSUT(accountId: "acc-1")
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(sut.name, "My Bank")
        XCTAssertEqual(sut.selectedType, .bankAccount)
        XCTAssertEqual(sut.currencyCode, "EUR")
        XCTAssertFalse(sut.isIncludedInTotal)
        XCTAssertEqual(sut.state, .editing)
    }

    func testEditMode_IsDefaultTrue_AndLocked_WhenEditingCurrentDefault() async throws {
        let account = Account(id: "acc-default", name: "Default Account", type: .cash, currencyCode: "USD")
        mockGetAccount.accountToReturn = account
        mockGetAccounts.accountsToReturn = [account]
        mockUserDefaults.defaultAccountId = "acc-default"

        let sut = makeStartedSUT(accountId: "acc-default")
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertTrue(sut.isDefault)
        XCTAssertTrue(sut.isDefaultLocked)
    }

    func testEditMode_IsDefaultFalse_NotLocked_WhenEditingNonDefaultAccount() async throws {
        let account = Account(id: "acc-other", name: "Other Account", type: .cash, currencyCode: "USD")
        mockGetAccount.accountToReturn = account
        mockGetAccounts.accountsToReturn = [account]
        mockUserDefaults.defaultAccountId = "some-other-id"

        let sut = makeStartedSUT(accountId: "acc-other")
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertFalse(sut.isDefault)
        XCTAssertFalse(sut.isDefaultLocked)
    }

    func testEditMode_TransitionsToError_WhenAccountNotFound() async throws {
        mockGetAccount.accountToReturn = nil

        let sut = makeStartedSUT(accountId: "missing-id")
        try await Task.sleep(nanoseconds: 100_000_000)

        if case .error = sut.state {
            // Expected
        } else {
            XCTFail("Expected .error state, got \(sut.state)")
        }
    }

    // MARK: - Save

    func testSave_Succeeds_TransitionsToSaved() async throws {
        let sut = makeStartedSUT()
        sut.name = "New Wallet"
        sut.initialBalance = "100"

        sut.save()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(sut.state, .saved)
        XCTAssertNotNil(mockCreateAccount.lastAccount)
        XCTAssertEqual(mockCreateAccount.lastAccount?.name, "New Wallet")
    }

    func testSave_SetsDefaultAccountId_WhenIsDefaultIsTrue() async throws {
        let sut = makeStartedSUT()
        sut.name = "Primary"
        sut.initialBalance = "0"
        sut.isDefault = true

        sut.save()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(sut.state, .saved)
        XCTAssertNotNil(mockUserDefaults.defaultAccountId)
        XCTAssertEqual(mockUserDefaults.defaultAccountId, mockCreateAccount.lastAccount?.id)
    }

    func testSave_ClearsDefaultAccountId_WhenIsDefaultFalse_AndAccountWasDefault() async throws {
        let account = Account(id: "acc-was-default", name: "Was Default", type: .cash, currencyCode: "USD")
        mockGetAccount.accountToReturn = account
        mockGetAccounts.accountsToReturn = [account]
        mockUserDefaults.defaultAccountId = "acc-was-default"

        let sut = makeStartedSUT(accountId: "acc-was-default")
        try await Task.sleep(nanoseconds: 100_000_000)

        // Manually disable isDefault even though it's locked in this scenario.
        // We test the save logic directly by calling loadAccount and then toggling.
        sut.loadAccount(account)
        sut.isDefault = false  // simulate user turning it off (testing save logic)

        sut.save()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertNil(mockUserDefaults.defaultAccountId)
    }

    func testSave_DoesNotTouchDefaultAccountId_WhenIsDefaultFalse_AndAccountWasNotDefault() async throws {
        // Pre-seed an existing account so checkIfFirstAccount() does NOT lock isDefault
        mockGetAccounts.accountsToReturn = [
            Account(id: "existing", name: "Existing", type: .cash, currencyCode: "USD")
        ]
        mockUserDefaults.defaultAccountId = "some-other-account"

        let sut = makeStartedSUT()
        // Let checkIfFirstAccount async task complete before proceeding
        try await Task.sleep(nanoseconds: 100_000_000)

        sut.name = "Secondary"
        sut.initialBalance = "50"
        // isDefault is false (accounts exist, so it was not locked)
        XCTAssertFalse(sut.isDefault)

        sut.save()
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(sut.state, .saved)
        XCTAssertEqual(mockUserDefaults.defaultAccountId, "some-other-account")
    }

    func testSave_RecordsTheSavedIcon() async {
        let sut = makeStartedSUT()
        sut.name = "Wallet"
        sut.setSelectedIcon("piggy-bank")

        sut.save()

        await waitUntil { sut.state == .saved }
        XCTAssertEqual(mockRecordIconUsage.recordedIconIds, ["piggy-bank"])
    }

    func testSave_DoesNotRecordTheIcon_WhenUseCaseThrows() async {
        mockCreateAccount.error = TestError.generic
        let sut = makeStartedSUT()
        sut.name = "Wallet"

        sut.save()

        await waitUntil {
            if case .error = sut.state { return true }
            return false
        }
        XCTAssertEqual(mockRecordIconUsage.recordedIconIds, [])
    }

    func testIconPickerRequest_UsesTheNameAndType() {
        let sut = makeStartedSUT()
        sut.name = "Rainy Day"
        sut.setAccountType(.savings)

        let request = sut.iconPickerRequest(recentIconIds: ["car"])

        XCTAssertEqual(request.currentIconId, AccountType.savings.iconId)
        XCTAssertEqual(request.name, "Rainy Day")
        XCTAssertEqual(request.subtitle, AccountType.savings.displayName)
        XCTAssertEqual(request.suggestionContext.parentIconId, AccountType.savings.iconId)
        XCTAssertEqual(request.recentIconIds, ["car"])
        XCTAssertEqual(request.sectionOrder, .account)
        XCTAssertEqual(request.suggestionName, "Rainy Day")
    }

    func testIconPickerRequest_SuggestsFromTheTypeWhileTheNameIsEmpty() {
        let sut = makeStartedSUT()
        sut.setAccountType(.creditCard)

        XCTAssertEqual(sut.iconPickerRequest(recentIconIds: []).suggestionName, AccountType.creditCard.displayName)
    }

    func testSave_TransitionsToError_WhenUseCaseThrows() async throws {
        mockCreateAccount.error = TestError.generic
        let sut = makeStartedSUT()
        sut.name = "Wallet"
        sut.initialBalance = "0"

        sut.save()
        // Wait for the failed save, not a fixed time: under parallel runs 100 ms wasn't always enough.
        await waitUntil {
            if case .error = sut.state { return true }
            return false
        }

        if case .error = sut.state {
            // Expected
        } else {
            XCTFail("Expected .error state, got \(sut.state)")
        }
    }

    // MARK: - Validation

    func testSave_TransitionsToError_WhenNameIsEmpty() {
        let sut = makeStartedSUT()
        sut.name = "   "
        sut.initialBalance = "100"

        sut.save()

        if case .error(let message) = sut.state {
            XCTAssertFalse(message.isEmpty)
        } else {
            XCTFail("Expected .error state for empty name, got \(sut.state)")
        }
    }

    func testSave_TransitionsToError_WhenBalanceIsInvalid() {
        let sut = makeStartedSUT()
        sut.name = "Wallet"
        sut.initialBalance = "not-a-number"

        sut.save()

        if case .error(let message) = sut.state {
            XCTAssertFalse(message.isEmpty)
        } else {
            XCTFail("Expected .error state for invalid balance, got \(sut.state)")
        }
    }

    // MARK: - resetForm

    func testResetForm_ClearsAllFields() {
        let sut = makeStartedSUT()
        sut.name = "Some name"
        sut.isDefault = true

        sut.resetForm()

        XCTAssertEqual(sut.name, "")
        XCTAssertFalse(sut.isDefault)
        XCTAssertFalse(sut.isDefaultLocked)
        XCTAssertEqual(sut.state, .editing)
    }

    // MARK: - Account type and icon

    func testSetAccountType_UpdatesTypeAndItsIcon_WhenIconWasNotPicked() {
        let sut = makeStartedSUT()

        sut.setAccountType(.savings)

        XCTAssertEqual(sut.selectedType, .savings)
        XCTAssertEqual(sut.selectedAccountType, .savings)
        XCTAssertEqual(sut.selectedIcon, AccountType.savings.iconId)
    }

    func testSetAccountType_KeepsAPickedIcon() {
        let sut = makeStartedSUT()
        sut.setSelectedIcon("coffee")

        sut.setAccountType(.loan)

        XCTAssertEqual(sut.selectedType, .loan)
        XCTAssertEqual(sut.selectedIcon, "coffee")
    }

    func testEditMode_IconFollowsType_WhenAccountUsesItsTypeIcon() async throws {
        mockGetAccount.accountToReturn = Account(
            id: "acc-1",
            name: "Wallet",
            type: .cash,
            currencyCode: "USD",
            icon: AccountType.cash.iconId
        )
        let sut = makeStartedSUT(accountId: "acc-1")
        await waitUntil { sut.state == .editing }

        sut.setAccountType(.eWallet)

        XCTAssertEqual(sut.selectedIcon, AccountType.eWallet.iconId)
    }

    // MARK: - deleteAccount

    func testDeleteAccount_DeletesTheEditedAccount_AndTransitionsToDeleted() async throws {
        mockGetAccount.accountToReturn = Account(id: "acc-9", name: "Old", type: .cash, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-9")
        await waitUntil { sut.state == .editing }

        sut.deleteAccount()
        await waitUntil { sut.state == .deleted }

        XCTAssertEqual(mockDeleteAccount.executedAccountIds, ["acc-9"])
    }

    func testDeleteAccount_DoesNothing_WhenCreatingANewAccount() async throws {
        let sut = makeStartedSUT()

        sut.deleteAccount()

        XCTAssertEqual(sut.state, .editing)
        XCTAssertTrue(mockDeleteAccount.executedAccountIds.isEmpty)
    }

    func testEditMode_KeepsCustomIcon_WhenTypeChanges() async throws {
        mockGetAccount.accountToReturn = Account(
            id: "acc-1",
            name: "Coffee fund",
            type: .cash,
            currencyCode: "USD",
            icon: "coffee"
        )
        let sut = makeStartedSUT(accountId: "acc-1")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }

        sut.setAccountType(.eWallet)

        XCTAssertEqual(sut.selectedIcon, "coffee")
    }

    func testEditMode_WithoutIcon_ShowsTypeIconAndFollowsTypeChanges() async throws {
        mockGetAccount.accountToReturn = Account(id: "acc-1", name: "Rainy day", type: .savings, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-1")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }
        XCTAssertEqual(sut.selectedIcon, AccountType.savings.iconId)

        sut.setAccountType(.loan)

        XCTAssertEqual(sut.selectedIcon, AccountType.loan.iconId)
    }

    func testResetForm_ForgetsAPickedIcon() {
        let sut = makeStartedSUT()
        sut.setSelectedIcon("coffee")

        sut.resetForm()
        sut.setAccountType(.loan)

        XCTAssertEqual(sut.selectedIcon, AccountType.loan.iconId)
    }

    func testSetSelectedIcon_ToTheTypeIcon_KeepsFollowingTheType() {
        let sut = makeStartedSUT()
        sut.setSelectedIcon(AccountType.cash.iconId)

        sut.setAccountType(.savings)

        XCTAssertEqual(sut.selectedIcon, AccountType.savings.iconId)
    }

    // MARK: - Errors, busy state and delete name

    func testDismissError_AfterFailedDelete_KeepsTheEditedAccount() async throws {
        mockDeleteAccount.error = TestError.generic
        mockGetAccount.accountToReturn = Account(id: "acc-9", name: "Old", type: .cash, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-9")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }
        sut.deleteAccount()
        await waitUntil { if case .error = sut.state { true } else { false } }

        sut.dismissError()

        XCTAssertEqual(sut.state, .editing)
        XCTAssertEqual(sut.name, "Old")
        XCTAssertEqual(sut.loadedAccount?.id, "acc-9")
        guard case .edit = sut.formMode else {
            return XCTFail("Form switched to create mode after the error")
        }
    }

    func testDeleteAccount_IsIgnored_WhileSaving() async throws {
        mockGetAccount.accountToReturn = Account(id: "acc-9", name: "Old", type: .cash, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-9")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }

        sut.save()
        sut.deleteAccount()
        await waitUntil { sut.state == .saved }

        XCTAssertTrue(mockDeleteAccount.executedAccountIds.isEmpty)
    }

    func testDeletionAccountName_IsTheSavedName_WhileTheNameIsBeingEdited() async throws {
        mockGetAccount.accountToReturn = Account(id: "acc-9", name: "Old", type: .cash, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-9")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }

        sut.name = ""

        XCTAssertEqual(sut.deletionAccountName, "Old")
    }

    func testSave_PersistsPickedTypeAndItsIcon() async throws {
        let sut = makeStartedSUT()
        sut.name = "Rainy day"
        sut.setAccountType(.savings)

        sut.save()
        await waitUntil { sut.state == .saved }

        XCTAssertEqual(mockCreateAccount.lastAccount?.type, .savings)
        XCTAssertEqual(mockCreateAccount.lastAccount?.icon, AccountType.savings.iconId)
    }

    func testFirstAccountCheckFailure_IsReportedToAnalytics() async {
        mockGetAccounts.error = TestError.generic
        _ = makeStartedSUT()

        await waitUntil { self.mockAnalytics.recordedErrors.count == 1 }

        XCTAssertEqual(mockAnalytics.events.first?.parameters["operation"], "read")
        XCTAssertEqual(mockAnalytics.events.first?.parameters["entity_type"], "account")
    }

    func testDeleteFailure_IsReportedToAnalytics() async throws {
        mockDeleteAccount.error = TestError.generic
        mockGetAccount.accountToReturn = Account(id: "acc-9", name: "Old", type: .cash, currencyCode: "USD")
        let sut = makeStartedSUT(accountId: "acc-9")
        await waitUntil { sut.state == .editing && sut.loadedAccount != nil }

        sut.deleteAccount()
        await waitUntil { self.mockAnalytics.recordedErrors.count == 1 }

        XCTAssertEqual(mockAnalytics.events.first?.parameters["operation"], "delete")
        XCTAssertEqual(mockAnalytics.events.first?.parameters["entity_type"], "account")
    }
}

// MARK: - Private Methods

private extension AddAccountViewModelTests {
    /// Builds the form's view model and starts it, as the screen's `.task` does.
    func makeStartedSUT(accountId: String? = nil) -> AddAccountViewModel {
        let sut = AddAccountViewModel(
            deps: MockAddAccountViewModelDeps(
                createAccountUseCase: mockCreateAccount,
                getAccountUseCase: mockGetAccount,
                getAccountsUseCase: mockGetAccounts,
                deleteAccountUseCase: mockDeleteAccount,
                recordIconUsageUseCase: mockRecordIconUsage,
                userDefaultsStorage: mockUserDefaults,
                analytics: mockAnalytics
            ),
            accountId: accountId
        )
        sut.start()
        return sut
    }
}
