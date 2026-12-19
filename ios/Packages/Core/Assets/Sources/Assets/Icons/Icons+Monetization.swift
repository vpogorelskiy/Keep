import Foundation

public extension Icons {
    /// The donation sheet (Support Keep) and the support card.
    enum Monetization {
        public static let hero = "heart.fill"
        public static let tierOne = "heart"
        public static let tierTen = "star"
        public static let tierTwentyFive = "gift"
        /// A donation waiting for approval (Ask to Buy).
        public static let pending = "clock.arrow.circlepath"
        public static let failed = "exclamationmark.circle.fill"
        /// The store returned no donation products.
        public static let unavailable = "exclamationmark.circle"
        /// The one-time support card on Overview.
        public static let supportCard = "heart.fill"
        public static let supportCardDismiss = "xmark"
    }
}
