/// The input side that SHA-1 and SHA-256 share: 64-byte blocks, then padding with the message's bit length.
struct MessageBuffer: Sendable {
    // MARK: - Public Methods

    /// Appends `bytes` and calls `compress` for every complete block.
    mutating func append(
        _ bytes: [UInt8],
        compress: (ArraySlice<UInt8>) -> Void
    ) {
        length &+= UInt64(bytes.count)
        var offset = 0
        if !pending.isEmpty {
            offset = min(Constants.blockSize - pending.count, bytes.count)
            pending.append(contentsOf: bytes[0..<offset])
            if pending.count == Constants.blockSize {
                compress(pending[...])
                pending.removeAll(keepingCapacity: true)
            }
        }
        while bytes.count - offset >= Constants.blockSize {
            compress(bytes[offset..<offset + Constants.blockSize])
            offset += Constants.blockSize
        }
        if offset < bytes.count {
            pending.append(contentsOf: bytes[offset...])
        }
    }

    /// Ends the message: a 1 bit, zeros up to 56 bytes of the last block, then the length in bits (big-endian).
    mutating func finish(compress: (ArraySlice<UInt8>) -> Void) {
        let bitLength = length &* UInt64(Constants.bitsPerByte)
        var padding: [UInt8] = [Constants.endMarker]
        let paddedCount = (pending.count + 1) % Constants.blockSize
        let zeros = (Constants.lengthOffset - paddedCount + Constants.blockSize) % Constants.blockSize
        padding.append(contentsOf: [UInt8](repeating: 0, count: zeros))
        for shift in stride(from: Constants.lengthByteCount - 1, through: 0, by: -1) {
            padding.append(UInt8(truncatingIfNeeded: bitLength >> (shift * Constants.bitsPerByte)))
        }
        append(padding, compress: compress)
    }

    // MARK: - Private Variables

    private var pending: [UInt8] = []
    private var length: UInt64 = 0

    // MARK: - Constants

    private enum Constants {
        static let blockSize = 64
        /// Where the 8-byte length starts in the last block.
        static let lengthOffset = 56
        static let lengthByteCount = 8
        static let endMarker: UInt8 = 0x80
        static let bitsPerByte = 8
    }
}
