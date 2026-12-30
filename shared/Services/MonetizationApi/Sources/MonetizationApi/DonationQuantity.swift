/// How many of one option a single purchase may buy: StoreKit allows 1 to 10.
public enum DonationQuantity {
    public static let range = 1...10

    /// `quantity` moved into `range`.
    public static func clamped(_ quantity: Int) -> Int {
        min(max(quantity, range.lowerBound), range.upperBound)
    }
}
