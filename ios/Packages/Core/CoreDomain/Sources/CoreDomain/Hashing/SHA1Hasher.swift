/// SHA-1 (FIPS 180-4), the same on every platform.
///
/// Only for the name-based UUIDs of `OccurrenceID`, whose algorithm the synced file's format fixes (RFC 4122
/// version 5). Not for security: SHA-1 is broken for that.
public struct SHA1Hasher: Sendable {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// The SHA-1 digest of `bytes`, 20 bytes.
    public static func hash(_ bytes: [UInt8]) -> [UInt8] {
        var hasher = SHA1Hasher()
        hasher.update(bytes: bytes)
        return hasher.finalize()
    }

    /// Adds `bytes` to the message.
    public mutating func update(bytes: [UInt8]) {
        var words = state
        message.append(bytes) { Self.compress($0, into: &words) }
        state = words
    }

    /// The digest of everything added so far, 20 bytes. The hasher can still take more input.
    public func finalize() -> [UInt8] {
        var ending = message
        var words = state
        ending.finish { Self.compress($0, into: &words) }
        return words.flatMap { word in
            stride(from: Constants.wordBits - Constants.bitsPerByte, through: 0, by: -Constants.bitsPerByte)
                .map { UInt8(truncatingIfNeeded: word >> $0) }
        }
    }

    // MARK: - Private Variables

    private var state = Constants.initialState
    private var message = MessageBuffer()

    // MARK: - Constants

    private enum Constants {
        static let bytesPerWord = 4
        static let bitsPerByte = 8
        static let wordBits = 32
        static let rounds = 80
        static let blockWords = 16
        static let initialState: [UInt32] = [0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476, 0xc3d2e1f0]
        static let roundsPerGroup = 20
        /// One per group of 20 rounds.
        static let roundConstants: [UInt32] = [0x5a827999, 0x6ed9eba1, 0x8f1bbcdc, 0xca62c1d6]
    }
}

// MARK: - Private Methods

// The variable names are those of FIPS 180-4, so the code can be read against the standard.
// swiftlint:disable identifier_name
private extension SHA1Hasher {
    static func compress(
        _ block: ArraySlice<UInt8>,
        into state: inout [UInt32]
    ) {
        var schedule = [UInt32](repeating: 0, count: Constants.rounds)
        for index in 0..<Constants.blockWords {
            let start = block.startIndex + index * Constants.bytesPerWord
            schedule[index] = block[start..<start + Constants.bytesPerWord].reduce(0) {
                $0 << Constants.bitsPerByte | UInt32($1)
            }
        }
        for index in Constants.blockWords..<Constants.rounds {
            schedule[index] = rotateLeft(
                schedule[index - 3] ^ schedule[index - 8] ^ schedule[index - 14] ^ schedule[index - 16],
                1
            )
        }
        var (a, b, c, d, e) = (state[0], state[1], state[2], state[3], state[4])
        for index in 0..<Constants.rounds {
            let (mix, constant) = mixAndConstant(round: index, b: b, c: c, d: d)
            let temp = rotateLeft(a, 5) &+ mix &+ e &+ constant &+ schedule[index]
            (e, d, c, b, a) = (d, c, rotateLeft(b, 30), a, temp)
        }
        for (index, value) in [a, b, c, d, e].enumerated() {
            state[index] = state[index] &+ value
        }
    }

    static func mixAndConstant(
        round: Int,
        b: UInt32,
        c: UInt32,
        d: UInt32
    ) -> (UInt32, UInt32) {
        let group = round / Constants.roundsPerGroup
        let constant = Constants.roundConstants[group]
        switch group {
        case 0: return ((b & c) | (~b & d), constant)
        case 2: return ((b & c) | (b & d) | (c & d), constant)
        default: return (b ^ c ^ d, constant)
        }
    }

    static func rotateLeft(
        _ value: UInt32,
        _ count: Int
    ) -> UInt32 {
        (value << count) | (value >> (Constants.wordBits - count))
    }
}
// swiftlint:enable identifier_name
