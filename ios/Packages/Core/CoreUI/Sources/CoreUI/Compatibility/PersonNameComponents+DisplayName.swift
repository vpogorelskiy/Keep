import Foundation

public extension PersonNameComponents {
    /// The name as the device's language writes it, or `nil` when it is empty. Android joins the given and family name.
    var displayName: String? {
        #if os(Android)
        // Foundation has no name formatter on Android.
        let name = [givenName, familyName].compactMap { $0 }.joined(separator: " ")
        #else
        let name = PersonNameComponentsFormatter.localizedString(from: self, style: .default)
        #endif
        return name.isEmpty ? nil : name
    }
}
