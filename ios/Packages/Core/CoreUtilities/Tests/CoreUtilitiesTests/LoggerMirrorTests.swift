@testable import CoreUtilities
import XCTest

final class LoggerMirrorTests: XCTestCase {
    func testMirrorAppendsMessagesToFile() throws {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
            .appendingPathComponent("app.log")
            .path
        defer { try? FileManager.default.removeItem(atPath: (path as NSString).deletingLastPathComponent) }

        Logger.shared.mirror(toFileAt: path)
        Logger.shared.info("first message")
        Logger.shared.error("second message")
        Logger.shared.flushMirror()

        let contents = try String(contentsOfFile: path, encoding: .utf8)
        let lines = contents.split(separator: "\n")
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines[0].contains("[INFO]") && lines[0].contains("first message"))
        XCTAssertTrue(lines[1].contains("[ERROR]") && lines[1].contains("second message"))
    }

    func testMirrorAppendsToExistingFile() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).log").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        FileManager.default.createFile(atPath: path, contents: Data("earlier launch\n".utf8))

        Logger.shared.mirror(toFileAt: path)
        Logger.shared.warning("next launch")
        Logger.shared.flushMirror()

        let contents = try String(contentsOfFile: path, encoding: .utf8)
        XCTAssertTrue(contents.hasPrefix("earlier launch\n"))
        XCTAssertTrue(contents.contains("next launch"))
    }
}
