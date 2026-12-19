import Foundation

/// Exchange rates from a base currency to other currencies (rate = amount in target per 1 unit of base).
public struct ExchangeRates: Sendable {
    public let baseCode: String
    public let rates: [String: Double]
    public let nextUpdateUnix: Int?

    public init(baseCode: String, rates: [String: Double], nextUpdateUnix: Int? = nil) {
        self.baseCode = baseCode
        self.rates = rates
        self.nextUpdateUnix = nextUpdateUnix
    }
}
