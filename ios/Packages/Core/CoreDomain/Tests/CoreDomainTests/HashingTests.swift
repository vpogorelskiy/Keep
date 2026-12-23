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

    func testPaddingBoundaries_MatchDigestsFromAnotherImplementation() {
        for vector in Constants.boundaryVectors {
            let input = Constants.boundaryInput(count: vector.length)

            XCTAssertEqual(HexEncoding.lowercase(SHA1Hasher.hash(input)), vector.sha1, "SHA-1, \(vector.length) bytes")
            XCTAssertEqual(
                HexEncoding.lowercase(SHA256Hasher.hash(input)),
                vector.sha256,
                "SHA-256, \(vector.length) bytes"
            )
        }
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

        /// Digests of ``boundaryInput(count:)`` for the lengths where the padding spills into another block,
        /// computed with Python's `hashlib`, so platforms without CryptoKit still have a cross-check.
        struct BoundaryVector {
            let length: Int
            let sha1: String
            let sha256: String
        }

        static let seed: UInt64 = 0x4B45_4550
        static let twoBlockInput = Array("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)
        static let millionA = [UInt8](repeating: UInt8(ascii: "a"), count: 1_000_000)

        static let boundaryVectors = [
            BoundaryVector(length: 55, sha1: "ddf57317ef34bfee3b6df83d359098930eb278bc",
                           sha256: "e7313d333c272e639f790978283f9eb392e843d0f29b7016828bb1daa4aac70b"),
            BoundaryVector(length: 56, sha1: "a0d492bb0fc889d0eca3bc137066ab6f4f74f369",
                           sha256: "4324d65f3c103567f5589c710bc08f8523f929a9272e3af36fc968e52abc6c27"),
            BoundaryVector(length: 57, sha1: "11a02dcf95859677a62e75024067c22b165d890f",
                           sha256: "35df609437dcfea3279283ab79fd554e2bf78f8f7ae2de532d8ee300b09e8f73"),
            BoundaryVector(length: 63, sha1: "c55856749bef509bdfe6bfebfc7bf4e793e82132",
                           sha256: "81c80242132f230c3bd41b3e63bbcff16107339549214a99614ff26664625055"),
            BoundaryVector(length: 64, sha1: "bede92be29c3874e1b54ddc77988d606fc857a8e",
                           sha256: "39e3d7b6b5d075d37d053ad89b24b41bef4f3c29760c84447cab3f3be1882241"),
            BoundaryVector(length: 65, sha1: "b05a80522b053d6dc7e0a517d0e70212c7dad11f",
                           sha256: "aacca6ff74fdbb296d165a45cecfa04e5127bc008770fbbdd48006f2d2fae95e"),
            BoundaryVector(length: 119, sha1: "504e27376a6e0f0dba8295b85cb25dc4dfa17d23",
                           sha256: "9ce7368e4daf32341631b492e80359dc9f594b48453cd0dd5bf0b19279cc177e"),
            BoundaryVector(length: 120, sha1: "82134b02fb3f702491be9bed581eeab59334acb2",
                           sha256: "7836b787757e95e58b3ca5aec90b1b004e8deba1e50e9675af9cabf1a13a04b5"),
            BoundaryVector(length: 121, sha1: "f004a54c50aa3705ccc2f03f21016ca6a25755cb",
                           sha256: "1189a98a00c71bc1848ea8bdc9700b442bee0be7c3f45172303f1ab0b6f1617e"),
            BoundaryVector(length: 127, sha1: "34d5e582029e9b9b85b2febe31da3db7cdabaaea",
                           sha256: "a8d23e75d936f303d248888d9b165ee543f4cbafcad3c9dd2a79bd84faa11d07"),
            BoundaryVector(length: 128, sha1: "a09133e6730ffe899efb70204cb5646cd5dc24ee",
                           sha256: "d2742f1f4ac6bb7ca2b239ee18402ba8b3f9f8e652d2a72973c2b9ba11c08cf6"),
            BoundaryVector(length: 129, sha1: "808aea332ce367541d37adae7f94e59c5c1a934e",
                           sha256: "307f8fc2c1622b92762e818d39a185d4d667ad49a4b07ceae1f4afa008a93ec4")
        ]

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

        static func boundaryInput(count: Int) -> [UInt8] {
            (0..<count).map { UInt8(truncatingIfNeeded: $0 &* 7 &+ 3) }
        }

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
