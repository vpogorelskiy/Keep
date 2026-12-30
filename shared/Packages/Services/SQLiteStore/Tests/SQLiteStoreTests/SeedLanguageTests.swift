@testable import SQLiteStore
import XCTest

final class SeedLanguageTests: XCTestCase {
    func testResolve_PrefersTheRegionalNameOverTheBaseLanguage() {
        XCTAssertEqual(resolve(["pt-BR"]), "pt-BR")
        XCTAssertEqual(resolve(["pt_BR"]), "pt-BR")
    }

    func testResolve_FallsBackToTheBaseLanguageForAnotherRegion() {
        XCTAssertEqual(resolve(["pt-PT"]), "pt")
        XCTAssertEqual(resolve(["de-CH"]), "de")
        XCTAssertEqual(resolve(["en-GB"]), "en")
    }

    func testResolve_MatchesTheScriptOfSerbianLatin() {
        let available: Set<String> = ["en", "sr-Latn"]
        XCTAssertEqual(SeedLanguage.resolve(preferences: ["sr-Latn"], available: available), "sr-Latn")
        XCTAssertEqual(SeedLanguage.resolve(preferences: ["sr-Latn-RS"], available: available), "sr-Latn")
        XCTAssertEqual(SeedLanguage.resolve(preferences: ["sr_Latn_RS"], available: available), "sr-Latn")
        // Cyrillic Serbian isn't covered, so the next preference decides.
        XCTAssertEqual(SeedLanguage.resolve(preferences: ["sr-RS"], available: available), "en")
    }

    func testResolve_SkipsAnUncoveredLanguageForTheNextPreference() {
        XCTAssertEqual(resolve(["ja-JP", "de-DE"]), "de")
    }

    func testResolve_FallsBackToEnglishWhenNoPreferenceIsCovered() {
        XCTAssertEqual(resolve(["ja-JP"]), "en")
        XCTAssertEqual(resolve([]), "en")
        XCTAssertEqual(resolve([""]), "en")
    }

    func testResolve_DoesNotTruncateAThreeLetterCodeIntoAnotherLanguage() {
        // "fil" (Filipino) used to be cut to "fi" and seeded in Finnish.
        XCTAssertEqual(resolve(["fil-PH"]), "en")
    }

    func testResolve_MapsGenericNorwegianToBokmal() {
        XCTAssertEqual(resolve(["no-NO"]), "nb")
        XCTAssertEqual(resolve(["nb-NO"]), "nb")
    }

    func testResolvedName_UsesTheFirstCoveredPreferenceElseEnglish() throws {
        let json = Data(#"{"en": "Cash", "pt": "Dinheiro", "pt-BR": "Grana"}"#.utf8)
        let name = try JSONDecoder().decode(LocalStoreHydrationService.LocalizedName.self, from: json)

        XCTAssertEqual(name.resolved(for: ["pt-BR"]), "Grana")
        XCTAssertEqual(name.resolved(for: ["pt-PT"]), "Dinheiro")
        XCTAssertEqual(name.resolved(for: ["ja", "fr"]), "Cash")
    }
}

// MARK: - Private Methods

private extension SeedLanguageTests {
    func resolve(_ preferences: [String]) -> String {
        SeedLanguage.resolve(
            preferences: preferences,
            available: ["en", "de", "pt", "pt-BR", "nb", "fi"]
        )
    }
}
