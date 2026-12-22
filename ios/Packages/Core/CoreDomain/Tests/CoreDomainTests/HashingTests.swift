@testable import CoreDomain
import XCTest
#if canImport(CryptoKit)
import CryptoKit
#endif

/// The hashes behind the ids of the synced file (`OccurrenceID`, `MerchantKey`). They are written out in
/// CoreDomain so every platform computes the same ids: the NIST vectors pin them, and on Apple platforms
/// CryptoKit checks them on inputs around every block boundary.
final class HashingTests: XCTestCase {
    func testSHA256_MatchesTheNISTVectors() {
        for vector in Constants.sha256Vectors {
            XCTAssertEqual(HexEncoding.lowercase(SHA256Hasher.hash(vector.input)), vector.digest, vector.name)
        }
    }

    func testSHA1_MatchesTheNISTVectors() {
        for vector in Constants.sha1Vectors {
            XCTAssertEqual(HexEncoding.lowercase(SHA1Hasher.hash(vector.input)), vector.digest, vector.name)
        }
    }

    func testDigestSizes() {
        XCTAssertEqual(SHA256Hasher.hash([]).count, 32)
        XCTAssertEqual(SHA1Hasher.hash([]).count, 20)
    }

    func testUpdatesInPieces_GiveTheDigestOfTheWhole() {
        let input = Constants.sampleInput(count: 1000)
        for chunk in [1, 3, 7, 55, 56, 63, 64, 65, 127, 128, 999] {
            var sha256 = SHA256Hasher()
            var sha1 = SHA1Hasher()
            for start in stride(from: 0, to: input.count, by: chunk) {
                let piece = Array(input[start..<min(start + chunk, input.count)])
                sha256.update(bytes: piece)
                sha1.update(bytes: piece)
            }
            XCTAssertEqual(sha256.finalize(), SHA256Hasher.hash(input), "SHA-256, chunks of \(chunk)")
            XCTAssertEqual(sha1.finalize(), SHA1Hasher.hash(input), "SHA-1, chunks of \(chunk)")
        }
    }

    func testFinalize_LeavesTheHasherUsable() {
        var hasher = SHA256Hasher()
        hasher.update(bytes: Array("a".utf8))
        let first = hasher.finalize()
        XCTAssertEqual(hasher.finalize(), first)
        hasher.update(bytes: Array("bc".utf8))
        XCTAssertEqual(HexEncoding.lowercase(hasher.finalize()), Constants.sha256Vectors[1].digest)
    }

    func testHexEncoding_PadsEveryByteToTwoDigits() {
        XCTAssertEqual(HexEncoding.lowercase([0x00, 0x0A, 0xFF, 0x10]), "000aff10")
        XCTAssertEqual(HexEncoding.lowercase([]), "")
    }

    #if canImport(CryptoKit)
    func testAgainstCryptoKit_OnEveryLengthAroundTheBlockBoundaries() {
        let input = Constants.sampleInput(count: 300)
        for count in 0...input.count {
            let bytes = Array(input.prefix(count))
            XCTAssertEqual(SHA256Hasher.hash(bytes), Array(SHA256.hash(data: bytes)), "SHA-256, \(count) bytes")
            XCTAssertEqual(SHA1Hasher.hash(bytes), Array(Insecure.SHA1.hash(data: bytes)), "SHA-1, \(count) bytes")
        }
    }

    func testAgainstCryptoKit_OnPseudoRandomInputs() {
        var generator = Constants.Generator(seed: Constants.seed)
        for _ in 0..<200 {
            let bytes = (0..<Int(generator.next() % 5000)).map { _ in UInt8(truncatingIfNeeded: generator.next()) }
            XCTAssertEqual(SHA256Hasher.hash(bytes), Array(SHA256.hash(data: bytes)), "SHA-256, \(bytes.count) bytes")
            XCTAssertEqual(SHA1Hasher.hash(bytes), Array(Insecure.SHA1.hash(data: bytes)), "SHA-1, \(bytes.count) bytes")
        }
    }
    #endif

    // MARK: - Constants

    private enum Constants {
        struct Vector {
            let name: String
            let input: [UInt8]
            let digest: String
        }

        static let seed: UInt64 = 0x4B45_4550
        static let twoBlockInput = Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)
        static let millionA = [UInt8](repeating: UInt8(ascii: "a"), count: 1_000_000)

        static let sha256Vectors = [
            Vector(
                name: "empty",
                input: [],
                digest: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
            ),
            Vector(
                name: "abc",
                input: Array("abc".utf8),
                digest: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
            ),
            Vector(
                name: "two blocks",
                input: twoBlockInput,
                digest: "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
            ),
            Vector(
                name: "a million a",
                input: millionA,
                digest: "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0"
            )
        ]

        static let sha1Vectors = [
            Vector(name: "empty", input: [], digest: "da39a3ee5e6b4b0d3255bfef95601890afd80709"),
            Vector(name: "abc", input: Array("abc".utf8), digest: "a9993e364706816aba3e25717850c26c9cd0d89d"),
            Vector(name: "two blocks", input: twoBlockInput, digest: "84983e441c3bd26ebaae4aa1f95129e5e54670f1"),
            Vector(name: "a million a", input: millionA, digest: "34aa973cd4c4daa4f61eeb2bdbad27316534016f")
        ]

        static func sampleInput(count: Int) -> [UInt8] {
            (0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) }
        }

        /// SplitMix64: the same inputs on every run.
        struct Generator {
            var state: UInt64

            init(seed: UInt64) {
                state = seed
            }

            mutating func next() -> UInt64 {
                state &+= 0x9E37_79B9_7F4A_7C15
                var value = state
                value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
                value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
                return value ^ (value >> 31)
            }
        }
    }
}
