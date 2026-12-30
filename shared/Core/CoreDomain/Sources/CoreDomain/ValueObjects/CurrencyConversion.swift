import Foundation

/// Converts amounts between currencies using stored exchange rates.
///
/// Where a rate is the number of units of that currency per 1 unit of the default currency (see
/// `CurrenciesApi.Currency.exchangeRate`).
public enum CurrencyConversion {
    // MARK: - Public Methods

    /// Returns `amount` converted from `sourceCode` to `targetCode`. Falls back to 1:1 when the codes
    /// match, either code is empty, or a rate is missing or not positive.
    public static func convert(
        _ amount: Amount,
        from sourceCode: String,
        to targetCode: String,
        ratesByCode: [String: Double]
    ) -> Amount {
        Amount(convertExactly(amount, from: sourceCode, to: targetCode, ratesByCode: ratesByCode))
    }

    /// Same as `convert`, without rounding the result, for totals that sum many converted amounts
    /// and round once.
    public static func convertExactly(
        _ amount: Amount,
        from sourceCode: String,
        to targetCode: String,
        ratesByCode: [String: Double]
    ) -> Decimal {
        guard sourceCode != targetCode, !sourceCode.isEmpty, !targetCode.isEmpty,
              let sourceRate = ratesByCode[sourceCode], sourceRate > 0,
              let targetRate = ratesByCode[targetCode], targetRate > 0 else {
            return amount.decimal
        }
        return amount.decimal / decimal(sourceRate) * decimal(targetRate)
    }
}

// MARK: - Private Methods

private extension CurrencyConversion {
    /// The decimal a rate was written as (its shortest round-trip form), so `1.1` is exactly 1.1.
    ///
    /// Same as `Decimal(shortest:)` in CoreUtilities, which CoreDomain can't depend on.
    static func decimal(_ rate: Double) -> Decimal {
        Decimal(string: String(rate)) ?? Decimal(rate)
    }
}
