import CoreDomain
import Foundation

/// An amount Wallet reported, in the payment's currency.
public struct WalletAmount: Equatable, Sendable {
    /// Always positive.
    public let amount: Amount
    /// ISO 4217 code, uppercased.
    public let currencyCode: String

    public init(
        amount: Amount,
        currencyCode: String
    ) {
        self.amount = amount
        self.currencyCode = currencyCode
    }
}

/// A currency a symbol may stand for, in the order the parser should try it.
public struct WalletCurrencyCandidate: Equatable, Sendable {
    public let code: String
    public let symbol: String

    public init(
        code: String,
        symbol: String
    ) {
        self.code = code
        self.symbol = symbol
    }
}

/// Reads the Amount text of Wallet's transaction trigger: `<number>` U+00A0 `<ISO code>`,
/// e.g. `580\u{A0}RSD` or `6.471\u{A0}RSD` (6 471), whatever the device locale. Also accepts the code
/// or a symbol before the number, and the other common separator styles.
///
/// Separators: when both `.` and `,` occur, the last one is the decimal mark. A single separator
/// followed by exactly three digits groups thousands (decimal instead for a currency with three
/// fraction digits, like KWD); followed by one or two digits it is the decimal mark. Spaces and
/// apostrophes only group thousands.
///
/// Anything else (no currency, a sign, two currencies, groups of the wrong size, zero) is
/// unreadable: `nil`, and the caller keeps the raw text for the user.
public struct WalletAmountParser {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// - Parameter candidates: currencies a symbol (`$`, `kr`) may stand for, first match wins
    ///   (the card account's currency, then the default currency). An ISO code needs none.
    public func parse(
        _ text: String,
        candidates: [WalletCurrencyCandidate]
    ) -> WalletAmount? {
        let characters = Array(text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let firstDigit = characters.firstIndex(where: \.isWalletDigit),
              let lastDigit = characters.lastIndex(where: \.isWalletDigit) else { return nil }
        let prefix = String(characters[..<firstDigit]).trimmingCharacters(in: .whitespaces)
        let suffix = String(characters[(lastDigit + 1)...]).trimmingCharacters(in: .whitespaces)
        // Exactly one side carries the currency.
        guard prefix.isEmpty != suffix.isEmpty else { return nil }
        let currencyText = prefix.isEmpty ? suffix : prefix
        guard let code = currencyCode(for: currencyText, candidates: candidates),
              let amount = amount(
                  from: characters[firstDigit...lastDigit],
                  fractionDigits: Amount.fractionDigits(currencyCode: code)
              ),
              amount > .zero else { return nil }
        return WalletAmount(amount: amount, currencyCode: code)
    }

    // MARK: - Constants

    private enum Constants {
        static let decimalMarks: Set<Character> = [".", ","]
        /// Thousands only: plain, no-break and narrow no-break spaces, apostrophes (Swiss style).
        static let groupMarks: Set<Character> = [" ", "\u{A0}", "\u{202F}", "'", "\u{2019}"]
        static let groupSize = 3
        static let maxDecimalDigits = 2
        static let isoCodeLength = 3
    }
}

// MARK: - Private Methods

private extension WalletAmountParser {
    func currencyCode(
        for text: String,
        candidates: [WalletCurrencyCandidate]
    ) -> String? {
        if text.count == Constants.isoCodeLength, text.allSatisfy({ $0.isASCII && $0.isLetter }) {
            return text.uppercased()
        }
        let match = candidates.first {
            $0.symbol.compare(text, options: [.caseInsensitive, .widthInsensitive]) == .orderedSame
        }
        return match?.code.uppercased()
    }

    /// The number between the first and the last digit, or `nil` when its separators don't make one.
    func amount(
        from characters: ArraySlice<Character>,
        fractionDigits: Int
    ) -> Amount? {
        guard characters.allSatisfy({
            $0.isWalletDigit || Constants.decimalMarks.contains($0) || Constants.groupMarks.contains($0)
        }) else { return nil }

        let decimalIndex = decimalMarkIndex(in: characters, fractionDigits: fractionDigits)
        let integerPart = decimalIndex.map { characters[..<$0] } ?? characters
        let fractionPart = decimalIndex.map { characters[($0 + 1)...] } ?? []

        guard fractionPart.allSatisfy(\.isWalletDigit),
              fractionPart.count <= max(Constants.maxDecimalDigits, fractionDigits),
              let integerDigits = groupedDigits(integerPart) else { return nil }
        let number = fractionPart.isEmpty ? integerDigits : integerDigits + "." + String(fractionPart)
        return Amount(string: number)
    }

    /// Where the decimal mark is, `nil` for a whole number.
    func decimalMarkIndex(
        in characters: ArraySlice<Character>,
        fractionDigits: Int
    ) -> Int? {
        let marks = characters.indices.filter { Constants.decimalMarks.contains(characters[$0]) }
        guard let last = marks.last else { return nil }
        let kinds = Set(marks.map { characters[$0] })
        if kinds.count > 1 {
            // "1.234,56" or "1,234.56": the last one is the decimal mark.
            return last
        }
        guard marks.count == 1 else {
            // "1.234.567": the same mark more than once only groups.
            return nil
        }
        let digitsAfter = characters.distance(from: last + 1, to: characters.endIndex)
        if digitsAfter == Constants.groupSize, fractionDigits != Constants.groupSize {
            return nil
        }
        return last
    }

    /// The digits of an integer part whose groups are valid ("6.471", "1 234 567"), or `nil`.
    ///
    /// The first group has 1–3 digits, every later one exactly 3.
    func groupedDigits(_ characters: ArraySlice<Character>) -> String? {
        let groups = characters.split(omittingEmptySubsequences: false) { !$0.isWalletDigit }
        guard let first = groups.first,
              (1...Constants.groupSize).contains(first.count),
              groups.dropFirst().allSatisfy({ $0.count == Constants.groupSize }) else { return nil }
        return groups.map { String($0) }.joined()
    }
}

// MARK: - Character

private extension Character {
    var isWalletDigit: Bool { isASCII && isNumber }
}
