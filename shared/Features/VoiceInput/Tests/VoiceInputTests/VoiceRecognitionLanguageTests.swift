import Foundation
@testable import VoiceInput
import XCTest

final class VoiceRecognitionLanguageTests: XCTestCase {
    override class func setUp() {
        super.setUp()
        CompiledCatalog.prepare()
    }

    func testAvailable_keepsOnlyWhatTheRecognizerSupports() {
        let supported = [Locale(identifier: "de-DE"), Locale(identifier: "ja-JP"), Locale(identifier: "ru-RU")]

        let result = VoiceRecognitionLanguage.available(supported: supported)

        XCTAssertEqual(result.map(\.identifier), ["de-DE", "ru-RU"].map { Locale(identifier: $0).identifier })
    }

    func testAvailable_whenThePlatformCantTell_offersEveryLanguage() {
        XCTAssertEqual(VoiceRecognitionLanguage.available(supported: nil), VoiceRecognitionLanguage.all)
    }

    func testResolve_storedLanguage_winsOverTheDevice() {
        XCTAssertEqual(resolve(stored: "de-DE").language.languageCode?.identifier, "de")
    }

    func testResolve_nothingStoredOrDefault_followsTheDevice() {
        XCTAssertEqual(resolve(stored: nil), deviceLocale)
        XCTAssertEqual(resolve(stored: ""), deviceLocale)
        XCTAssertEqual(resolve(stored: VoiceRecognitionLanguage.defaultIdentifier), deviceLocale)
    }

    func testResolve_storedLanguageNoLongerAvailable_followsTheDevice() {
        XCTAssertEqual(resolve(stored: "ja-JP"), deviceLocale)
    }

    // MARK: - Private Variables

    private let deviceLocale = Locale(identifier: "fr-FR")
}

// MARK: - Private Methods

private extension VoiceRecognitionLanguageTests {
    func resolve(stored: String?) -> Locale {
        VoiceRecognitionLanguage.resolve(
            stored: stored,
            available: VoiceRecognitionLanguage.all,
            deviceLocale: deviceLocale
        )
    }
}
