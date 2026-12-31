@testable import DocumentFileStorage
import Foundation
import XCTest

final class TemporaryFilesTests: XCTestCase {
    private let caches = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: caches)
    }

    func testReplace_keepsTheNameAndTheContents() throws {
        let file = try replace(name: "Budget 2026.csv", text: "a;b")

        XCTAssertEqual(file.lastPathComponent, "Budget 2026.csv")
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "a;b")
    }

    func testReplace_deletesTheFileBefore() throws {
        _ = try replace(name: "first.csv", text: "1")
        _ = try replace(name: "second.csv", text: "2")

        XCTAssertEqual(try names(), ["second.csv"])
    }

    func testReplace_anyNameLandsInTheFolder() throws {
        for (name, expected) in [
            ("../x.csv", "_.._x.csv"), ("a/b.csv", "a_b.csv"), ("/etc/hosts", "_etc_hosts"),
            ("..", "_.."), (".", "_."), ("", "_"), (".hidden", ".hidden")
        ] {
            _ = try replace(name: name, text: name)

            XCTAssertEqual(try names(), [expected], "name: \(name)")
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: caches.path), ["shared"], "name: \(name)")
        }
    }
}

// MARK: - Private Methods

private extension TemporaryFilesTests {
    func replace(
        name: String,
        text: String
    ) throws -> URL {
        try TemporaryFiles.replace(in: "shared", name: name, contents: Data(text.utf8), caches: caches)
    }

    func names() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: caches.appendingPathComponent("shared").path)
    }
}
