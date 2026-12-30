import Assets
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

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
///
/// On Android a glyph comes from the Assets bundle as on iOS, and the two names that aren't glyphs from the
/// app module's symbol sets (ADR 0079). Only the symbols the shared screens fall back to
/// are known: a transaction row's, and the icon of a category without one.
public struct CatalogOrSystemIcon: View {
    // MARK: - Constructors

    public init(iconId: String) {
        self.iconId = iconId
    }

    // MARK: - UI Structure

    #if os(Android)
    public var body: some View {
        if IconCatalog.shared.contains(iconId) {
            Image(iconId, bundle: .module)
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
        } else if Self.androidSymbols.contains(iconId) {
            Image(icon: iconId)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
        } else {
            Image(CatalogIconID.category, bundle: .module)
                .renderingMode(.original)
                .resizable()
                .scaledToFit()
        }
    }
    #else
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
    #endif

    // MARK: - Private Variables

    private let iconId: String
}

// MARK: - Private Methods

#if os(Android)
private extension CatalogOrSystemIcon {
    static let androidSymbols: Set<String> = [
        Icons.Categories.default,
        Icons.Transactions.split,
        Icons.Transactions.TransactionType.expense,
        Icons.Transactions.TransactionType.income,
        Icons.Transactions.TransactionType.transfer,
        Icons.Transactions.siriDraft,
        Icons.Transactions.applePayDraft
    ]
}
#else
private extension CatalogOrSystemIcon {
    static func catalogImage(_ iconId: String) -> UIImage? {
        UIImage(named: IconCatalog.imageName(for: iconId), in: .module, compatibleWith: nil)
    }

    static func isCustomSymbol(_ iconId: String) -> Bool {
        UIImage(named: iconId, in: AssetsBundle.bundle, with: nil)?.isSymbolImage == true
    }
}
#endif
