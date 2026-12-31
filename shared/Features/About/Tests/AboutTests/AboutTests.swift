import AboutApi
import CoreUI
import XCTest
@testable import About
@testable import Assets

final class OpenSourceLibraryCatalogTests: XCTestCase {
    func testListsTheLinkedLibrariesSortedByName() {
        let libraries = OpenSourceLibraryCatalog.libraries()

        XCTAssertFalse(libraries.isEmpty)
        XCTAssertEqual(libraries.map(\.name), libraries.map(\.name).sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        })
        XCTAssertEqual(Set(libraries.map(\.id)).count, libraries.count, "Library ids must be unique")
        #if os(Android)
        let linkedIds = ["automerge", "factory", "skip"]
        #else
        let linkedIds = ["automerge", "factory", "firebase"]
        #endif
        for id in linkedIds {
            XCTAssertTrue(libraries.contains { $0.id == id }, "Missing \(id)")
        }
    }

    func testEveryLibraryHasItsLicenseText() {
        for library in OpenSourceLibraryCatalog.libraries() {
            let text = OpenSourceLibraryCatalog.licenseText(for: library)
            XCTAssertFalse(text?.isEmpty ?? true, "No bundled license for \(library.id)")
        }
    }

    /// Android's list, read from the sources: About's tests can't be built for Android (`android/AGENTS.md`), and the
    /// iOS bundle leaves the folder out. Skipped where the sources aren't there (Xcode Cloud).
    func testAndroidLibraries_HaveUniqueIdsAndALicenseEach() throws {
        var package = URL(fileURLWithPath: #filePath)
        for _ in 0..<3 { package.deleteLastPathComponent() }
        let folder = package.appendingPathComponent("Sources/About/Resources/LicensesAndroid")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.path), "No sources at \(folder.path)")

        let list = try Data(contentsOf: folder.appendingPathComponent("open-source-libraries.json"))
        let ids = try JSONDecoder().decode([OpenSourceLibrary].self, from: list).map(\.id)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".txt") }

        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertEqual(Set(files), Set(ids.map { "license-\($0).txt" }))
        for file in files {
            XCTAssertFalse(try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8).isEmpty, file)
        }
    }
}

final class AboutLinksTests: XCTestCase {
    func testSupportEmailCarriesSubjectAndBody() throws {
        let url = try XCTUnwrap(AboutLinks.supportEmail(subject: "Keep support", body: "Line 1\nLine 2"))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))

        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, AboutLinks.supportEmailAddress)
        XCTAssertEqual(components.queryItems?.first { $0.name == "subject" }?.value, "Keep support")
        XCTAssertEqual(components.queryItems?.first { $0.name == "body" }?.value, "Line 1\nLine 2")
    }

    func testPrivacyPolicyIsThePublishedFileOfTheLanguage() {
        for language in ["en", "pt-BR", "sr-Latn"] {
            XCTAssertEqual(
                AboutLinks.privacyPolicy(language: language).absoluteString,
                "https://github.com/vpogorelskiy/Keep/blob/main/docs/legal/privacy-policy.\(language).md"
            )
        }
    }

    func testPrivacyPolicyInAnUnpublishedLanguage_IsTheEnglishOne() {
        XCTAssertEqual(AboutLinks.privacyPolicy(language: "ja"), AboutLinks.privacyPolicy(language: "en"))
        XCTAssertEqual(AboutLinks.privacyPolicy(language: ""), AboutLinks.privacyPolicy(language: "en"))
    }

    /// Skipped where the repository isn't there (Xcode Cloud runs the tests without the sources).
    func testPublishedPolicyLanguagesMatchTheLegalFolder() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<7 { root.deleteLastPathComponent() }
        let folder = root.appendingPathComponent("docs/legal")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.path), "No sources at \(folder.path)")

        let languages = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasPrefix("privacy-policy.") && $0.hasSuffix(".md") }
            .map { String($0.dropFirst("privacy-policy.".count).dropLast(".md".count)) }

        XCTAssertEqual(Set(languages), AppLinks.privacyPolicyLanguages)
    }

    func testTermsOfUse_OnlyOnIOS() {
        #if os(Android)
        XCTAssertNil(AboutLinks.termsOfUse)
        #else
        XCTAssertEqual(AboutLinks.termsOfUse?.host, "www.apple.com")
        #endif
    }

    func testIcons8LinkPointsAtIcons8() {
        XCTAssertEqual(AboutLinks.icons8.host, "icons8.com")
    }
}

final class LicenseReflowTests: XCTestCase {
    func testJoinsWrappedLinesAndKeepsParagraphs() {
        let text = "Copyright (c) 2022 Someone\n\nPermission is hereby granted,\n   free of charge.\n\n\n1. First item\n"

        XCTAssertEqual(
            OpenSourceLibraryCatalog.reflowed(text),
            "Copyright (c) 2022 Someone\n\nPermission is hereby granted, free of charge.\n\n1. First item"
        )
    }
}

final class AppInfoTests: XCTestCase {
    func testVersionCombinesShortVersionAndBuild() {
        let info = AppInfo(info: ["CFBundleShortVersionString": "1.4", "CFBundleVersion": "212"])

        XCTAssertEqual(info.version, "1.4 (212)")
    }

    func testVersionOmitsAnEmptyBuild() {
        let info = AppInfo(info: ["CFBundleShortVersionString": "1.4", "CFBundleVersion": ""])

        XCTAssertEqual(info.version, "1.4")
    }

    func testNamePrefersDisplayNameAndFallsBackToBundleName() {
        XCTAssertEqual(
            AppInfo(info: ["CFBundleDisplayName": "Keep", "CFBundleName": "KeepBundleName"]).name,
            "Keep"
        )
        XCTAssertEqual(AppInfo(info: ["CFBundleName": "KeepBundleName"]).name, "KeepBundleName")
        XCTAssertEqual(AppInfo(info: [:]).name, "")
    }

    func testDiagnosticsListAppThenDeviceBelowASeparator() {
        let info = AppInfo(info: [
            "CFBundleDisplayName": "Keep",
            "CFBundleShortVersionString": "1.4",
            "CFBundleVersion": "212"
        ])

        XCTAssertEqual(
            info.diagnostics(system: "iOS 26.1", model: "iPhone17,3"),
            "\n\n—\nKeep · 1.4 (212)\niOS 26.1 · iPhone17,3"
        )
    }
}

final class AppLinksTests: XCTestCase {
    /// Settings › Rate app: the App Store page of Keep with the write-a-review action.
    func testWriteReview_IsTheAppStorePageWithTheReviewAction() {
        XCTAssertEqual(AppLinks.appStoreURL(id: "123").absoluteString, "https://apps.apple.com/app/id123")
        XCTAssertEqual(
            AppLinks.writeReviewURL(id: "123").absoluteString,
            "https://apps.apple.com/app/id123?action=write-review"
        )
        XCTAssertEqual(AppLinks.writeReview, AppLinks.writeReviewURL(id: AppLinks.appStoreId))
    }

    /// About › Share Keep shares the same App Store page.
    func testShareLink_IsTheAppStorePage() {
        XCTAssertEqual(AboutLinks.appStore, AppLinks.appStore)
    }

    /// The id comes from the bundle's `KeepAppStoreID` (the `KEEP_APP_STORE_ID` build setting).
    func testAppStoreId_ComesFromTheBundle() throws {
        XCTAssertEqual(AppLinks.appStoreId(in: try bundle(appStoreId: "6745406378")), "6745406378")
    }

    /// Without a usable id (no key, a setting that wasn't expanded) the links use the placeholder,
    /// which `fastlane release` refuses.
    func testAppStoreId_Unusable_FallsBackToThePlaceholder() throws {
        XCTAssertEqual(AppLinks.appStoreId(in: try bundle(appStoreId: nil)), Constants.placeholder)
        XCTAssertEqual(AppLinks.appStoreId(in: try bundle(appStoreId: "$(KEEP_APP_STORE_ID)")), Constants.placeholder)
        XCTAssertEqual(AppLinks.appStoreId(in: try bundle(appStoreId: "")), Constants.placeholder)
    }
}

// MARK: - Private Methods

private extension AppLinksTests {
    enum Constants {
        static let placeholder = "0000000000"
    }

    /// A bundle on disk whose Info.plist has only `KeepAppStoreID` (or nothing).
    func bundle(appStoreId: String?) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        var info: [String: Any] = ["CFBundleIdentifier": "test.\(UUID().uuidString)"]
        info["KeepAppStoreID"] = appStoreId
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: url.appendingPathComponent("Info.plist"))
        return try XCTUnwrap(Bundle(url: url))
    }
}
