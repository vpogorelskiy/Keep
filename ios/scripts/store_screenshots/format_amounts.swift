// Formats amounts the way the app does (NumberFormatter .currency, see CurrencyFormatter), for
// mockup_texts.py. stdin: [{"id", "locale", "currency", "value", "kind"}], kind = cur | cur0 | pct |
// compact. stdout: {"<id>": "<text>"}.
import Foundation

struct Request: Decodable {
    let id: String
    let locale: String
    let currency: String
    let value: String
    let kind: String
}

func format(_ request: Request) -> String {
    let locale = Locale(identifier: request.locale)
    let value = Decimal(string: request.value, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    let number = NSDecimalNumber(decimal: value)
    switch request.kind {
    case "month":
        // value = "YYYY-MM"; the Transactions, Budget and Overview month title ("LLLLyyyy").
        let parts = request.value.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let date = calendar.date(from: DateComponents(year: parts.first, month: parts.last, day: 1)) ?? Date()
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.setLocalizedDateFormatFromTemplate("LLLLyyyy")
        return formatter.string(from: date)
    case "pct":
        return number.doubleValue.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    case "compact":
        return number.doubleValue.formatted(
            .currency(code: request.currency)
                .notation(.compactName)
                .precision(.fractionLength(0...1))
                .locale(locale)
        )
    default:
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = request.currency
        formatter.locale = locale
        if request.kind == "cur0" {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
        }
        return formatter.string(from: number) ?? request.value
    }
}

let input = FileHandle.standardInput.readDataToEndOfFile()
let requests: [Request]
do {
    requests = try JSONDecoder().decode([Request].self, from: input)
} catch {
    FileHandle.standardError.write(Data("format_amounts: input is not a request list: \(error)\n".utf8))
    exit(1)
}
var result: [String: String] = [:]
for request in requests {
    result[request.id] = format(request)
}
let output = (try? JSONSerialization.data(withJSONObject: result, options: [.sortedKeys])) ?? Data()
FileHandle.standardOutput.write(output)
