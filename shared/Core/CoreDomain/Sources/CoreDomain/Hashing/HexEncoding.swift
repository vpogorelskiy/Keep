/// Hexadecimal text of bytes, without Foundation's `String(format:)`.
public enum HexEncoding {
    // MARK: - Public Methods

    /// The lowercase hexadecimal text of `bytes`, two digits per byte.
    public static func lowercase(_ bytes: [UInt8]) -> String {
        var text = ""
        text.reserveCapacity(bytes.count * Constants.digitsPerByte)
        for byte in bytes {
            text.append(Constants.digits[Int(byte >> Constants.nibbleBits)])
            text.append(Constants.digits[Int(byte & Constants.nibbleMask)])
        }
        return text
    }

    // MARK: - Constants

    private enum Constants {
        static let digits = Array("0123456789abcdef")
        static let digitsPerByte = 2
        static let nibbleBits: UInt8 = 4
        static let nibbleMask: UInt8 = 0x0F
    }
}
