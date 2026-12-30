# Transactions Tests

This directory contains comprehensive unit tests for the Transactions feature module.

## Test Structure

### Mocks (`/Mocks`)
- `MockGetAccountsUseCase.swift` - Mock for account retrieval
- `MockGetCategoriesUseCase.swift` - Mock for category retrieval  
- `MockGetCurrenciesUseCase.swift` - Mock for currency retrieval
- `MockGetTransactionsUseCase.swift` - Mock for transaction retrieval
- `MockObserveTransactionsUseCase.swift` - Mock for reactive transaction observation
- `MockCreateTransactionUseCase.swift` - Mock for transaction creation
- `MockUserDefaultsStorage.swift` - Mock for user defaults storage

### ViewModel Tests (`/Presentation`)

#### TransactionFormViewModelTests.swift
Tests for transaction creation form logic, including:

**Amount Sign Tests:**
- ✅ Expenses saved with negative amounts
- ✅ Income saved with positive amounts
- ✅ Transfers saved with negative `amount` (from account) and positive `toAmount` (to account)
- ✅ Same-currency transfers
- ✅ Different-currency transfers with proper signs

**Amount Validation Tests:**
- ✅ Decimal number validation
- ✅ Comma-to-dot conversion
- ✅ Single separator enforcement
- ✅ Non-numeric character removal
- ✅ Two decimal place rounding

**Form Validation Tests:**
- ✅ Empty amount rejection
- ✅ Zero amount rejection
- ✅ Missing account rejection
- ✅ Valid expense acceptance
- ✅ Transfer without destination rejection
- ✅ Transfer to same account rejection
- ✅ Valid transfer acceptance

**Edit Transaction Tests:**
- ✅ Loading existing expense displays absolute value
- ✅ Loading existing income displays absolute value
- ✅ Loading existing transfer displays absolute values

**Persistence Tests:**
- ✅ Last used account ID is saved

#### TransactionsViewModelTests.swift
Tests for transaction list and summary logic, including:

**Net Amount Tests (No Account Selected):**
- ✅ Expenses are negative
- ✅ Income is positive
- ✅ Transfers are excluded from totals
- ✅ Mixed transaction calculations

**Net Amount Tests (Account Selected - Transfers):**
- ✅ Transfer FROM selected account counted as expense (negative)
- ✅ Transfer TO selected account counted as income (positive)
- ✅ Mixed transactions with transfers

**Multi-Currency Tests:**
- ✅ Currency conversion to default currency
- ✅ Multi-currency income calculations
- ✅ Transfer with different currencies and proper sign handling

**Section Tests:**
- ✅ Transactions grouped by date
- ✅ Section totals calculated correctly (no account selected, transfers excluded)
- ✅ Section totals calculated correctly (account selected, transfers included)
- ✅ Multi-currency section totals with conversion

**Period Filtering Tests:**
- ✅ Filter by day

**Edge Cases:**
- ✅ Empty transaction list
- ✅ Zero amount transactions

## Test Coverage

### TransactionFormViewModel
- **Total Tests:** 19
- **Coverage Areas:**
  - Amount validation and formatting
  - Transaction creation with correct signs
  - Form validation
  - Edit transaction loading
  - User defaults persistence

### TransactionsViewModel
- **Total Tests:** 16
- **Coverage Areas:**
  - Net amount calculations
  - Transfer handling based on account selection
  - Multi-currency conversions
  - Section grouping and totals
  - Period filtering

## Running Tests

### From Xcode
1. Open `Keep.xcodeproj`
2. Select the target device (iPhone simulator)
3. Navigate to the Test Navigator (⌘+6)
4. Find `TransactionsTests` in the test list
5. Run all tests or individual test classes

### From Command Line

**Build tests:**
```bash
cd ios
xcodebuild build-for-testing -scheme Transactions \
  -destination 'platform=iOS Simulator,name=iPhone 15'
```

**Note:** The Transactions scheme needs to be configured for testing in Xcode. Until then, tests should be run from Xcode's Test Navigator.

## Test Architecture

All tests follow the **Arrange-Act-Assert** pattern:

```swift
func testExample() async {
    // Given (Arrange)
    mockGetAccounts.accounts = [...]
    
    // When (Act)
    let result = await sut.createTransaction()
    
    // Then (Assert)
    XCTAssertTrue(result)
    XCTAssertEqual(mockCreateTransaction.createdTransactions.count, 1)
}
```

### Test Lifecycle
- `setUp()`: Initialize mocks and system under test (SUT)
- `tearDown()`: Clean up Factory container and reset mocks
- Tests run on `@MainActor` since ViewModels are main-actor isolated

### Async Testing
Tests use `async`/`await` with small delays for async initialization:
```swift
try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
```

## Key Testing Patterns

### 1. Amount Sign Verification
```swift
// Expense: user enters 50, stored as -50
XCTAssertEqual(transaction?.amount, -50.00)

// Income: user enters 100, stored as 100
XCTAssertEqual(transaction?.amount, 100.00)

// Transfer: user enters 200, stored as -200 (from) and 200 (to)
XCTAssertEqual(transaction?.amount, -200.00)
XCTAssertEqual(transaction?.toAmount, 200.00)
```

### 2. Transfer Logic Based on Account Selection
```swift
// No account selected: transfers excluded
XCTAssertEqual(sut.netAmount, incomeTotal - expenseTotal) // transfers = 0

// Account selected: transfers counted as expense or income
XCTAssertEqual(sut.netAmount, incomeTotal - expenseTotal - transfersOut + transfersIn)
```

### 3. Multi-Currency Conversion
```swift
// EUR rate = 1.1 (1 USD = 1.1 EUR)
// -110 EUR expense converts to -100 USD
XCTAssertEqual(sut.netAmount, -100.0, accuracy: 0.01)
```

## Future Enhancements

- [ ] Add tests for draft transactions
- [ ] Add tests for transaction editing (update existing)
- [ ] Add tests for transaction deletion
- [ ] Add tests for tag management
- [ ] Add tests for project association
- [ ] Add tests for search/filtering
- [ ] Add integration tests with real repository
- [ ] Add UI tests for transaction flows

## Dependencies

Tests depend on:
- `XCTest` - iOS testing framework
- `@testable import Transactions` - Access to internal types
- `Factory` - Dependency injection for mocks
- `CoreDomain` - Domain entities
- `CoreUtilities` - UserDefaults storage protocol
- `AccountsApi`, `CategoriesApi`, `CurrenciesApi` - Feature protocols
