import Assets
import SwiftUI
import UIKit

/// Renders the icon of a category, account, transaction or favorite.
///
/// A catalogue icon (`"salad"`), otherwise an SF Symbol (`"gearshape"`, read-only fallback for ids that older
/// files may hold), otherwise a custom symbol from the Assets bundle (a Phosphor glyph such as
/// `Icons.Transactions.income`, or `Icons.Transactions.split`), otherwise the catalogue's placeholder,
/// so an unknown id never leaves an empty space. Symbols take the foreground style; catalogue images keep
/// their colours.
///
/// The catalogue wins when an id is both a catalogue icon and an SF Symbol (`folder`, `wallet`, `car`…).
/// For app chrome (tab bar, toolbars, settings, menus, empty states) use `Image(icon:)` with
/// `Icons.*` instead of this view.
public struct CatalogOrSystemIcon: View {
    // MARK: - Constructors

    public init(iconId: String) {
        self.iconId = iconId
    }

    // MARK: - UI Structure

    public var body: some View {
        Group {
            if let catalogImage = Self.catalogImage(iconId) {
                Image(uiImage: catalogImage)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
            } else if UIImage(systemName: iconId) != nil {
                Image(systemName: iconId)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
            } else if Self.isCustomSymbol(iconId) {
                Image(customSymbol: iconId)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
            } else if let placeholder = Self.catalogImage(CatalogIconID.category) {
                Image(uiImage: placeholder)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
            }
        }
    }

    // MARK: - Private Variables

    private let iconId: String
}

// MARK: - Private Methods

private extension CatalogOrSystemIcon {
    static func catalogImage(_ iconId: String) -> UIImage? {
        UIImage(named: IconCatalog.imageName(for: iconId), in: .module, compatibleWith: nil)
    }

    static func isCustomSymbol(_ iconId: String) -> Bool {
        UIImage(named: iconId, in: AssetsBundle.bundle, with: nil)?.isSymbolImage == true
    }
}
