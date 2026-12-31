import Assets
import CoreUtilities
import Foundation

/// Every address the About screen opens.
///
/// The legal documents and the App Store page come from `AppLinks`. The support address is also
/// named in the privacy policy (`docs/legal/`), so change both together.
enum AboutLinks {
    // MARK: - Public Variables

    static let supportEmailAddress = Constants.supportEmailAddress
    static let termsOfUse = AppLinks.termsOfUse
    static let icons8 = url(Constants.icons8)
    static let appStore = AppLinks.appStore

    /// The privacy policy in the app's current language.
    static var privacyPolicy: URL {
        #if os(Android)
        AppLinks.privacyPolicy(language: AppLanguage.translation())
        #else
        AppLinks.privacyPolicy
        #endif
    }

    // MARK: - Public Methods

    static func privacyPolicy(language: String) -> URL {
        AppLinks.privacyPolicy(language: language)
    }

    /// A `mailto:` link to support with the subject and body filled in.
    static func supportEmail(subject: String, body: String) -> URL? {
        var components = URLComponents()
        components.scheme = Constants.mailtoScheme
        components.path = Constants.supportEmailAddress
        components.queryItems = [
            URLQueryItem(name: Constants.subjectKey, value: subject),
            URLQueryItem(name: Constants.bodyKey, value: body)
        ]
        return components.url
    }

    // MARK: - Constants

    private enum Constants {
        static let supportEmailAddress = "support.keepapp@gmail.com"
        static let icons8 = "https://icons8.com"
        static let mailtoScheme = "mailto"
        static let subjectKey = "subject"
        static let bodyKey = "body"
    }
}

// MARK: - Private Methods

private extension AboutLinks {
    /// The addresses are compile-time constants, so a malformed one is a programming error.
    static func url(_ string: String) -> URL {
        guard let url = URL(string: string) else {
            preconditionFailure("Malformed About link: \(string)")
        }
        return url
    }
}
