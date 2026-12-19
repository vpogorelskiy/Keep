import Assets
import UIKit
import XCTest
@testable import Icons

@MainActor
final class IconsTests: XCTestCase {
    // MARK: - Catalogue

    func testCatalogSectionsFollowDisplayOrder() {
        let sections = Self.catalog.sections.map(\.section)

        XCTAssertEqual(sections, IconSection.allCases)
    }

    func testCatalogIdsAreUniqueAndBare() {
        let ids = Self.catalog.sections.flatMap(\.iconIds)

        XCTAssertGreaterThan(ids.count, Constants.minimumIconCount)
        XCTAssertEqual(Set(ids).count, ids.count, "duplicate icon ids")
        XCTAssertTrue(ids.allSatisfy { !$0.hasPrefix(Constants.legacyPrefix) })
    }

    /// Only Keep's own card drawings are tracked in git (KEEP-160); the other catalogue
    /// images are merged in at build time from `~/.config/keep/icons/` when that folder
    /// exists, so in a package-only or CI build they are absent by design.
    func testTrackedCardIconsHaveAssets() {
        let missing = Constants.trackedCards.filter {
            UIImage(named: IconCatalog.imageName(for: $0), in: Self.resourceBundle, compatibleWith: nil) == nil
        }

        XCTAssertEqual(missing, [])
    }

    func testCatalogNamesDoNotShadowSystemSymbols() {
        XCTAssertNil(UIImage(named: Constants.sharedName, in: Self.resourceBundle, compatibleWith: nil))
        XCTAssertNotEqual(IconCatalog.imageName(for: Constants.sharedName), Constants.sharedName)
    }

    func testOldIdsAreNotPartOfTheCatalog() {
        for oldId in Constants.oldIds {
            XCTAssertFalse(Self.catalog.contains(oldId), oldId)
        }
    }

    func testCardIconsAreKept() {
        for iconId in Constants.cards {
            XCTAssertTrue(Self.catalog.contains(iconId), iconId)
        }
    }

    func testDefaultIconIdsExistInCatalog() {
        let defaults = [CatalogIconID.category]

        for iconId in defaults {
            XCTAssertTrue(Self.catalog.contains(iconId), iconId)
        }
    }

    func testBrandsAreFlagged() {
        XCTAssertTrue(Self.catalog.isBrand(Constants.brandId))
        XCTAssertFalse(Self.catalog.isBrand(Constants.sharedName))
    }

    // MARK: - Metadata

    func testEveryIconHasMetadataInEveryAppLanguage() throws {
        for language in Constants.appLanguages {
            for iconId in Self.catalog.sections.flatMap(\.iconIds) {
                let label = "\(language)/\(iconId)"
                let metadata = try XCTUnwrap(Self.catalog.metadata(for: iconId, language: language), label)
                XCTAssertFalse(metadata.name.isEmpty, label)
                XCTAssertTrue(Constants.keywordCountRange.contains(metadata.keywords.count), label)
            }
        }
    }

    func testRegionalFilesOverrideOnlyTheWordsThatDiffer() {
        let britishPetrol = Self.catalog.metadata(for: Constants.overriddenInBritishEnglish, language: Constants.britishEnglish)
        let englishPetrol = Self.catalog.metadata(for: Constants.overriddenInBritishEnglish, language: Constants.english)
        XCTAssertNotEqual(britishPetrol, englishPetrol)

        let brazilianCar = Self.catalog.metadata(for: Constants.sharedName, language: Constants.brazilianPortuguese)
        XCTAssertEqual(brazilianCar, Self.catalog.metadata(for: Constants.sharedName, language: Constants.portuguese))
    }

    func testRegionalAndUnknownLanguagesFallBackToEnglish() {
        let english = Self.catalog.metadata(for: Constants.sharedName, language: Constants.english)

        XCTAssertNotNil(english)
        XCTAssertEqual(Self.catalog.metadata(for: Constants.sharedName, language: Constants.unknownLanguage), english)
        XCTAssertEqual(Self.catalog.metadata(for: Constants.sharedName, language: Constants.regionalEnglishPosix), english)
    }

    func testUnknownIconHasNoMetadata() {
        XCTAssertNil(Self.catalog.metadata(for: Constants.oldIds[0], language: Constants.english))
    }

    // MARK: - Rendering

    /// Split rows store no icon id: they pass the split custom symbol, which `CatalogOrSystemIcon` must
    /// reach after the catalogue and SF lookups miss.
    func testSplitSymbolIsAnAssetsCustomSymbol() {
        let split = Icons.Transactions.split

        XCTAssertFalse(Self.catalog.contains(split))
        XCTAssertNil(UIImage(systemName: split))
        XCTAssertEqual(UIImage(named: split, in: AssetsBundle.bundle, with: nil)?.isSymbolImage, true)
    }

    // MARK: - Private Variables

    private static let resourceBundle = IconsTestSupport.resourceBundle
    private static let catalog = IconsTestSupport.catalog

    // MARK: - Constants

    private enum Constants {
        static let minimumIconCount = 400
        static let legacyPrefix = "colorful-"
        static let sharedName = "car"
        static let brandId = "netflix"
        static let oldIds = [
            "colorful-salad", "small-business", "sedan",
            "debit-card-green", "debit-card-purple", "debit-card-red", "debit-card-yellow"
        ]
        static let cards = [
            "debit-card", "card-black", "card-green", "card-purple", "card-red", "card-teal", "card-yellow"
        ]
        static let trackedCards = [
            "card-black", "card-green", "card-purple", "card-red", "card-teal", "card-yellow"
        ]
        static let english = "en"
        static let britishEnglish = "en-GB"
        static let portuguese = "pt"
        static let brazilianPortuguese = "pt-BR"
        static let overriddenInBritishEnglish = "gas-station"
        static let appLanguages = [
            "en", "en-GB", "pt-BR", "ru", "de", "es", "fr", "it", "pt", "nl",
            "sv", "nb", "da", "fi", "pl", "cs", "sk", "uk", "ro", "hu", "sr-Latn"
        ]
        static let unknownLanguage = "ja"
        static let regionalEnglishPosix = "en_GB"
        static let keywordCountRange = 4...15
    }
}
