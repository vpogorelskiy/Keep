import CurrenciesApi
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ExchangeRatesError: Error, LocalizedError {
    case unsupportedCode
    case apiError(String)
    case networkError(String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .unsupportedCode:
            return "Unsupported currency code"
        case .apiError(let message):
            return message
        case .networkError(let message):
            return message
        case .invalidResponse:
            return "Invalid response from exchange rates API"
        }
    }
}

private let openAccessBaseURL = "https://open.er-api.com/v6/latest"

public final class GetExchangeRatesUseCaseImpl: GetExchangeRatesUseCase {
    // MARK: - Constructors

    public init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Public Methods

    public func execute(baseCode: String) async throws -> ExchangeRates {
        let code = baseCode.uppercased().trimmingCharacters(in: .whitespaces)
        guard code.count == 3 else {
            throw ExchangeRatesError.unsupportedCode
        }
        guard let url = URL(string: "\(openAccessBaseURL)/\(code)") else {
            throw ExchangeRatesError.invalidResponse
        }

        let data: Data
        do {
            let (responseData, _) = try await session.data(from: url)
            data = responseData
        } catch {
            throw ExchangeRatesError.networkError(error.localizedDescription)
        }

        let response: ExchangeRateResponse
        do {
            response = try JSONDecoder().decode(ExchangeRateResponse.self, from: data)
        } catch {
            throw ExchangeRatesError.invalidResponse
        }

        guard response.result == "success" else {
            if let errorType = response.errorType, errorType == "unsupported-code" {
                throw ExchangeRatesError.unsupportedCode
            }
            throw ExchangeRatesError.apiError(response.errorType ?? "Unknown API error")
        }

        return ExchangeRates(
            baseCode: response.baseCode,
            rates: response.rates,
            nextUpdateUnix: response.timeNextUpdateUnix
        )
    }

    // MARK: - Private Variables

    private let session: URLSession
}
