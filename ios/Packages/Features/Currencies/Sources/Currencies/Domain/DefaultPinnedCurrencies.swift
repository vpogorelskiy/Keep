import Foundation

/// The currencies pinned on first launch: the local currency, EUR, USD and a few regional extras.
enum DefaultPinnedCurrencies {
    // MARK: - Public Methods

    /// Pins for a device in `regionCode` whose local (default) currency is `localCurrencyId`,
    /// limited to codes in `availableIds`, at most `Constants.maxCount`.
    static func currencyIds(
        localCurrencyId: String,
        regionCode: String?,
        availableIds: Set<String>
    ) -> [String] {
        let extras = regionCode.flatMap { Constants.regionalExtras[$0.uppercased()] } ?? []
        var seen = Set<String>()
        let codes = ([localCurrencyId.uppercased()] + Constants.global + extras)
            .filter { availableIds.contains($0) && seen.insert($0).inserted }
        return Array(codes.prefix(Constants.maxCount))
    }

    // MARK: - Constants

    private enum Constants {
        static let maxCount = 5
        static let global = ["EUR", "USD"]
        static let regionalExtras: [String: [String]] = [
            "AU": ["NZD"],
            "NZ": ["AUD"],
            "HK": ["CNY"],
            "MO": ["HKD", "CNY"],
            "CN": ["HKD"],
            "SG": ["MYR"],
            "MY": ["SGD"],
            "UA": ["PLN"],
            "BY": ["RUB"],
            "KZ": ["RUB"],
            "KG": ["RUB"],
            "AM": ["RUB"],
            "GE": ["RUB"],
            "AE": ["INR"],
            "SA": ["INR"],
            "QA": ["INR"],
            "KW": ["INR"],
            "BH": ["INR"],
            "OM": ["INR"],
            "DK": ["SEK", "NOK"],
            "SE": ["NOK", "DKK"],
            "NO": ["SEK", "DKK"]
        ]
    }
}
