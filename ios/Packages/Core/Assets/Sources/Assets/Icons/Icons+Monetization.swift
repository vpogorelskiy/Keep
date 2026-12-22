import Foundation

public extension Icons {
    /// The donation sheet (Support Keep) and the support card.
    enum Monetization {
        public static let hero = "glyph.heart.fill"
        public static let tierOne = "glyph.heart"
        public static let tierTen = "glyph.star"
        public static let tierTwentyFive = "glyph.gift"
        /// A donation waiting for approval (Ask to Buy).
        public static let pending = "glyph.clock-counter-clockwise"
        public static let failed = "glyph.warning-circle.fill"
        /// The store returned no donation products.
        public static let unavailable = "glyph.warning-circle"
        /// The one-time support card on Overview.
        public static let supportCard = "glyph.heart.fill"
        public static let supportCardDismiss = "glyph.x"
    }
}
