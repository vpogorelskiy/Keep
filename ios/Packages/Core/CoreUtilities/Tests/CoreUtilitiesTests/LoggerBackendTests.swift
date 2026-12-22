@testable import CoreUtilities
import XCTest

/// `Logger.shared` is never given a test backend: test classes run in parallel, so each test makes its own
/// `Logger`.
final class LoggerBackendTests: XCTestCase {
    func testEveryLevel_ReachesTheBackendWithItsLevelAndTheFormattedLine() {
        let backend = RecordingBackend()
        let logger = Logger(backend: backend)

        logger.debug("d")
        logger.info("i")
        logger.warning("w")
        logger.error("e")

        XCTAssertEqual(backend.lines.map(\.level), [.debug, .info, .warning, .error])
        XCTAssertEqual(backend.lines.map(\.tag), ["[DEBUG]", "[INFO]", "[WARNING]", "[ERROR]"])
        XCTAssertTrue(backend.lines[3].message.contains("[LoggerBackendTests.swift:"))
        XCTAssertTrue(backend.lines[3].message.hasSuffix(" - e"))
    }

    func testUse_SendsLaterLinesToTheNewBackendOnly() {
        let first = RecordingBackend()
        let second = RecordingBackend()
        let logger = Logger(backend: first)

        logger.info("before")
        logger.use(second)
        logger.info("after")

        XCTAssertEqual(first.lines.count, 1)
        XCTAssertEqual(second.lines.count, 1)
        XCTAssertTrue(second.lines[0].message.hasSuffix(" - after"))
    }

    func testBackendAndMirror_BothGetTheLine() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).log").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let backend = RecordingBackend()
        let logger = Logger(backend: backend)

        logger.mirror(toFileAt: path)
        logger.error("both")
        logger.flushMirror()

        XCTAssertEqual(backend.lines.count, 1)
        XCTAssertTrue(try String(contentsOfFile: path, encoding: .utf8).contains("both"))
    }

    func testStandardErrorBackend_WritesOneLinePerMessage() throws {
        let pipe = Pipe()
        let backend = StandardErrorLogBackend(output: pipe.fileHandleForWriting)

        backend.write("first", level: .info)
        backend.write("second", level: .error)
        try pipe.fileHandleForWriting.close()

        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        XCTAssertEqual(text, "first\nsecond\n")
    }

    func testANewLogger_WritesToStandardErrorUntilABackendIsInstalled() {
        let logger = Logger()

        XCTAssertTrue(logger.currentBackend() is StandardErrorLogBackend)
        logger.info("logged before install")
    }
}

private final class RecordingBackend: LogBackend, @unchecked Sendable {
    struct Line {
        let message: String
        let level: LogLevel

        var tag: String {
            String(message.prefix { $0 != " " })
        }
    }

    var lines: [Line] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    func write(
        _ message: String,
        level: LogLevel
    ) {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(Line(message: message, level: level))
    }

    private let lock = NSLock()
    private var recorded: [Line] = []
}
