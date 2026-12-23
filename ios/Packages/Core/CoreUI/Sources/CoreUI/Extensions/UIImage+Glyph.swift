#if canImport(UIKit)
import Assets
import UIKit

public extension UIImage {
    /// The UIKit twin of `Image(icon:)`, for `UIImage` APIs (menus, `NSTextAttachment`, `UIImageView`).
    convenience init?(
        icon name: String,
        weight: IconWeight = .regular
    ) {
        if GlyphNames.isGlyph(name) {
            self.init(named: GlyphNames.resolve(name, weight: weight), in: AssetsBundle.bundle, with: nil)
        } else {
            self.init(systemName: name)
        }
    }
}
#endif
