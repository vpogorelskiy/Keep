import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import SwiftUI

// MARK: - Transaction Section View Model

public struct TransactionSectionViewModel: Identifiable {
    // MARK: - Public Variables

    public let id: Date
    public let date: Date
    public let formattedDate: String
    public let dayTotal: Amount
    public let formattedDayTotal: String
    public let rowViewModels: [TransactionRowViewModel]
    public let isDraftSection: Bool

    // MARK: - Constructors

    public init(
        date: Date,
        rowViewModels: [TransactionRowViewModel],
        totalAmount: Amount,
        currencyCode: String,
        isDraftSection: Bool = false,
        formatDay: (Date) -> String
    ) {
        self.id = date
        self.date = date
        self.rowViewModels = rowViewModels
        self.isDraftSection = isDraftSection
        self.dayTotal = totalAmount
        // "−$22.00" / "+$2,435.70": the typographic minus and an explicit plus, like row amounts.
        let magnitude = CurrencyFormatter.format(amount: totalAmount.magnitude.decimal, currencyCode: currencyCode)
        let kind: MoneyKind = totalAmount < .zero ? .expense : (totalAmount > .zero ? .income : .transfer)
        self.formattedDayTotal = MoneyFormatting.signedText(magnitude, kind: kind)

        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            self.formattedDate = Strings.Transactions.today
        } else if calendar.isDateInYesterday(date) {
            self.formattedDate = Strings.Transactions.yesterday
        } else {
            self.formattedDate = formatDay(date)
        }
    }

    public init(draftsTitle: String, rowViewModels: [TransactionRowViewModel]) {
        let sentinel = Date(timeIntervalSince1970: 0)
        self.id = sentinel
        self.date = sentinel
        self.rowViewModels = rowViewModels
        self.isDraftSection = true
        self.dayTotal = 0
        self.formattedDayTotal = ""
        self.formattedDate = draftsTitle
    }
}
