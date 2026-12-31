import Foundation

/// The legal documents and the app's store page, shared by every screen that links to them.
///
/// The privacy policy is read from `docs/legal/` of the public repository, one file per language. The App
/// Store id is never written in code: it's the `KEEP_APP_STORE_ID` build setting
/// (`Config/Shared.xcconfig`), which the app's Info.plist passes on as `KeepAppStoreID`. `fastlane release`
/// fails while it's still a placeholder.
public enum AppLinks {
    // MARK: - Public Variables

    /// The terms of use (About › Terms of use).
    ///
    /// `nil` on Android, which hides the row: the text is Apple's license agreement for App Store apps, and Keep has no
    /// terms of its own yet. Return their address here once it does.
    public static let termsOfUse: URL? = {
        #if os(Android)
        nil
        #else
        url(Constants.termsOfUse)
        #endif
    }()
    /// Keep's numeric App Store id, from the main bundle (see the type's documentation).
    public static let appStoreId = appStoreId(in: .main)
    /// Keep's store page (About › Share Keep; the incoming-file sheet's update button).
    ///
    /// The App Store on iOS, Google Play on Android.
    public static let appStore: URL = {
        #if os(Android)
        url(Constants.googlePlay)
        #else
        appStoreURL(id: appStoreId)
        #endif
    }()
    /// The page to review Keep on (Settings › Rate app). Unlike `requestReview()`, which iOS shows at most three
    /// times a year, it always opens. Google Play has no address for the review form, so it is the store page there.
    public static let writeReview: URL = {
        #if os(Android)
        appStore
        #else
        writeReviewURL(id: appStoreId)
        #endif
    }()

    #if !os(Android)
    /// The privacy policy in the app's current language.
    ///
    /// Not on Android, where this package can't tell the language; `AboutLinks` passes it.
    public static var privacyPolicy: URL {
        privacyPolicy(language: Bundle.module.preferredLocalizations.first ?? Constants.fallbackLanguage)
    }
    #endif

    /// The languages `docs/legal/` has a policy in. Add one when its file is published, not before: the
    /// link would lead nowhere. `AboutTests` compares this with the folder.
    static let privacyPolicyLanguages: Set<String> = [
        "cs", "da", "de", "en", "en-GB", "es", "fi", "fr", "hu", "it", "nb", "nl", "pl", "pt", "pt-BR", "ro",
        "ru", "sk", "sr-Latn", "sv", "uk"
    ]

    // MARK: - Public Methods

    /// The bundle's `KeepAppStoreID`. A bundle without a usable one (package tests, previews) gets the
    /// placeholder, which `fastlane release` never lets through because it checks the build setting.
    public static func appStoreId(in bundle: Bundle) -> String {
        guard let id = bundle.object(forInfoDictionaryKey: Constants.appStoreIdKey) as? String,
              !id.isEmpty, id.allSatisfy(\.isASCIIDigit) else {
            return Constants.placeholderAppStoreId
        }
        return id
    }

    /// Returns the App Store page of the app with `id`.
    public static func appStoreURL(id: String) -> URL {
        url(Constants.appStorePrefix + id)
    }

    /// Returns the App Store review form of the app with `id`.
    public static func writeReviewURL(id: String) -> URL {
        url(Constants.appStorePrefix + id + Constants.writeReviewQuery)
    }

    /// The policy in `language` when it's published in it, otherwise in English.
    public static func privacyPolicy(language: String) -> URL {
        let published = privacyPolicyLanguages.contains(language) ? language : Constants.fallbackLanguage
        return url(Constants.privacyPolicyPrefix + published + Constants.privacyPolicySuffix)
    }

    // MARK: - Constants

    private enum Constants {
        static let privacyPolicyPrefix = "https://github.com/vpogorelskiy/Keep/blob/main/docs/legal/privacy-policy."
        static let privacyPolicySuffix = ".md"
        static let fallbackLanguage = "en"
        static let appStorePrefix = "https://apps.apple.com/app/id"
        /// The id is `PRODUCT_BUNDLE_IDENTIFIER` in `android/Skip.env`.
        static let googlePlay = "https://play.google.com/store/apps/details?id=com.vpogorelskiy.keep"
        static let appStoreIdKey = "KeepAppStoreID"
        /// Same as the build setting's placeholder (`KEEP_APP_STORE_ID`).
        static let placeholderAppStoreId = "0000000000"
        static let writeReviewQuery = "?action=write-review"
        /// Apple's standard EULA, used as the app's terms of use.
        static let termsOfUse = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
    }
}

// MARK: - Private Methods

private extension AppLinks {
    /// For compile-time constants only, where a malformed address is a programming error.
    static func url(_ string: String) -> URL {
        guard let url = URL(string: string) else {
            preconditionFailure("Malformed link: \(string)")
        }
        return url
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
