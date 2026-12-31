import CoreUtilities
import Foundation

/// A currency, with its exchange rate against the default currency.
public struct Currency: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let symbol: String
    public let country: String
    public let exchangeRate: Double

    public init(id: String, name: String, symbol: String, country: String, exchangeRate: Double = 1.0) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.country = country
        self.exchangeRate = exchangeRate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        symbol = try container.decode(String.self, forKey: .symbol)
        country = try container.decode(String.self, forKey: .country)
        exchangeRate = try container.decodeIfPresent(Double.self, forKey: .exchangeRate) ?? 1.0
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, symbol, country, exchangeRate
    }
}

public extension Currency {
    var localizedName: String {
        Locale.app.localizedString(forCurrencyCode: id) ?? name
    }

    /// False when the rates service had no rate for this currency. Rates are stored as 0 then,
    /// and conversions fall back to 1:1.
    var hasRate: Bool {
        exchangeRate > 0
    }
}
