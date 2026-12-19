#if DEBUG
import CoreDomain
import CurrenciesApi
import Foundation

// MARK: - Preview Data

/// Static sample data for SwiftUI previews. All entity IDs are stable so that
/// transactions correctly resolve their account and category references.
public enum PreviewData {

    // MARK: - Accounts

    public static let checkingAccount = Account(
        id: "preview-acc-checking",
        name: "Chase Checking",
        type: .bankAccount,
        currencyCode: "USD",
        initialBalance: 5000,
        transactionsBalance: -657.50,
        icon: "building.columns.fill",
        color: "#1A73E8"
    )

    public static let savingsAccount = Account(
        id: "preview-acc-savings",
        name: "Savings",
        type: .bankAccount,
        currencyCode: "USD",
        initialBalance: 10000,
        transactionsBalance: 2150.00,
        icon: "banknote.fill",
        color: "#34A853"
    )

    public static let cashAccount = Account(
        id: "preview-acc-cash",
        name: "Cash",
        type: .cash,
        currencyCode: "USD",
        initialBalance: 200,
        transactionsBalance: -115.00,
        icon: "dollarsign.circle.fill",
        color: "#FBBC04"
    )

    public static let accounts: [Account] = [checkingAccount, savingsAccount, cashAccount]

    // MARK: - Categories

    public static let foodCategory = SpendingCategory(
        id: "preview-cat-food",
        name: "Food & Drink",
        icon: "fork.knife",
        type: .expense
    )

    public static let transportCategory = SpendingCategory(
        id: "preview-cat-transport",
        name: "Transport",
        icon: "car.fill",
        type: .expense
    )

    public static let salaryCategory = SpendingCategory(
        id: "preview-cat-salary",
        name: "Salary",
        icon: "briefcase.fill",
        type: .income
    )

    public static let entertainmentCategory = SpendingCategory(
        id: "preview-cat-entertainment",
        name: "Entertainment",
        icon: "tv.fill",
        type: .expense
    )

    public static let categories: [SpendingCategory] = [
        foodCategory, transportCategory, salaryCategory, entertainmentCategory
    ]

    // MARK: - Currencies

    public static let usd = Currency(
        id: "USD",
        name: "US Dollar",
        symbol: "$",
        country: "United States",
        exchangeRate: 1.0
    )

    public static let eur = Currency(
        id: "EUR",
        name: "Euro",
        symbol: "€",
        country: "European Union",
        exchangeRate: 0.92
    )

    public static let currencies: [Currency] = [usd, eur]

    // MARK: - Transactions (today)

    public static let todayExpense1 = CoreDomain.Transaction(
        id: "preview-tx-1",
        type: .expense,
        fromAmount: 12.50,
        toAmount: 0,
        fromAccountId: checkingAccount.id,
        toAccountId: "",
        categoryId: foodCategory.id,
        description: "Morning coffee",
        date: Calendar.current.date(byAdding: .hour, value: -2, to: Date()) ?? Date()
    )

    public static let todayExpense2 = CoreDomain.Transaction(
        id: "preview-tx-2",
        type: .expense,
        fromAmount: 45.00,
        toAmount: 0,
        fromAccountId: checkingAccount.id,
        toAccountId: "",
        categoryId: transportCategory.id,
        date: Calendar.current.date(byAdding: .hour, value: -5, to: Date()) ?? Date()
    )

    public static let todayIncome = CoreDomain.Transaction(
        id: "preview-tx-3",
        type: .income,
        fromAmount: 0,
        toAmount: 3500.00,
        fromAccountId: "",
        toAccountId: checkingAccount.id,
        categoryId: salaryCategory.id,
        description: "Monthly salary",
        date: Calendar.current.date(byAdding: .hour, value: -8, to: Date()) ?? Date()
    )

    // MARK: - Transactions (yesterday)

    public static let yesterdayExpense1 = CoreDomain.Transaction(
        id: "preview-tx-4",
        type: .expense,
        fromAmount: 89.99,
        toAmount: 0,
        fromAccountId: checkingAccount.id,
        toAccountId: "",
        categoryId: entertainmentCategory.id,
        description: "Netflix + Spotify",
        date: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    )

    public static let yesterdayExpense2 = CoreDomain.Transaction(
        id: "preview-tx-5",
        type: .expense,
        fromAmount: 32.40,
        toAmount: 0,
        fromAccountId: cashAccount.id,
        toAccountId: "",
        categoryId: foodCategory.id,
        date: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    )

    public static let yesterdayTransfer = CoreDomain.Transaction(
        id: "preview-tx-6",
        type: .transfer,
        fromAmount: 500.00,
        toAmount: 500.00,
        fromAccountId: checkingAccount.id,
        toAccountId: savingsAccount.id,
        date: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
    )

    public static let transactions: [CoreDomain.Transaction] = [
        todayExpense1, todayExpense2, todayIncome,
        yesterdayExpense1, yesterdayExpense2, yesterdayTransfer
    ]
}
#endif
