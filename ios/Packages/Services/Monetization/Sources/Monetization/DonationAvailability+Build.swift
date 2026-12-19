import CoreUtilities
import Foundation
import MonetizationApi

extension DonationAvailability {
    /// The bundle's switch for the donation services. A missing or unusable value is a build mistake: tips are
    /// then off, so Support Keep never opens onto an empty store, and the mistake is logged.
    static func isEnabledLogging(in bundle: Bundle) -> Bool {
        guard let isEnabled = isEnabled(in: bundle) else {
            Logger.shared.error("DonationAvailability: KeepTipsEnabled in Info.plist is missing or not YES/NO, so tips are off")
            return false
        }
        return isEnabled
    }
}
