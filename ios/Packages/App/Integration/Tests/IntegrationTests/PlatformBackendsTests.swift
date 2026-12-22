import XCTest
@testable import CoreUtilities
@testable import Icons
@testable import Integration

/// `PlatformBackends.install()` itself touches the shared singletons, which parallel test classes also use,
/// so the wiring is checked on instances made here.
final class PlatformBackendsTests: XCTestCase {
    func testWire_GivesTheLoggerTheOSLogBackendAndTheSuggesterTheNaturalLanguageLemmatizer() throws {
        let logger = CoreUtilities.Logger()
        let suggester = IconSuggester(search: .shared)

        PlatformBackends.wire(logger: logger, suggester: suggester)

        XCTAssertTrue(logger.currentBackend() is OSLogBackend)
        XCTAssertTrue(suggester.currentLemmatizer is NLWordLemmatizer)
    }

    func testAnUnwiredLoggerAndSuggester_UseTheSharedPackagesDefaults() {
        XCTAssertTrue(CoreUtilities.Logger().currentBackend() is StandardErrorLogBackend)
        XCTAssertFalse(IconSuggester(search: .shared).currentLemmatizer is NLWordLemmatizer)
    }

    func testEveryIntentEntryPoint_InstallsThePlatformBackendsFirst() throws {
        let source = try String(contentsOf: Self.intentEntryPointsURL, encoding: .utf8)
        let bodies = source.components(separatedBy: "public static func").dropFirst()

        XCTAssertFalse(bodies.isEmpty)
        for body in bodies {
            let name = body.prefix { $0 != "(" }
            XCTAssertTrue(body.contains("PlatformBackends.install()"), "\(name) does not install the backends")
        }
    }

    private static var intentEntryPointsURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Integration/Intents/IntentEntryPoints.swift")
    }
}
