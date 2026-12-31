import Foundation

/// DTO for ExchangeRate-API Open Access response (https://open.er-api.com/v6/latest/{BASE_CODE}).
struct ExchangeRateResponse: Decodable {
    let result: String
    let baseCode: String
    let rates: [String: Double]
    let timeNextUpdateUnix: Int?
    let errorType: String?

    enum CodingKeys: String, CodingKey {
        case result
        case baseCode = "base_code"
        case rates
        case timeNextUpdateUnix = "time_next_update_unix"
        case errorType = "error-type"
    }
}
