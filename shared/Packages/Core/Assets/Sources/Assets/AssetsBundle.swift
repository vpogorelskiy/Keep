import Foundation

/// Exposes the Assets SwiftPM bundle to other modules.
///
/// `Bundle.module` is only directly accessible from within the Assets module.
public enum AssetsBundle {
    public static let bundle: Bundle = .module
}
