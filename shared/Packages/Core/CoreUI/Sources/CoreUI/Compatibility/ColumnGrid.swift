import SwiftUI

/// Cells in equally wide columns, row by row, for a few items between other content.
///
/// `LazyVGrid` on iOS. SkipUI's lazy grid has to be alone in a scroll view, so Android stacks plain rows.
public struct ColumnGrid<Item: Identifiable, Cell: View>: View {
    // MARK: - Constructors

    /// - Parameter spacing: the space between columns and between rows.
    public init(
        _ items: [Item],
        columns: Int,
        spacing: CGFloat,
        @ViewBuilder cell: @escaping (Item) -> Cell
    ) {
        self.items = items
        self.columns = columns
        self.spacing = spacing
        self.cell = cell
    }

    // MARK: - UI Structure

    public var body: some View {
        #if os(Android)
        VStack(spacing: spacing) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { start in
                HStack(spacing: spacing) {
                    ForEach(items[start..<min(start + columns, items.count)]) { item in
                        cell(item)
                            .frame(maxWidth: .infinity)
                    }
                    // Keeps the cells of an unfinished row at a column's width.
                    ForEach(items.count..<max(start + columns, items.count), id: \.self) { _ in
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .frame(height: 0)
                    }
                }
            }
        }
        #else
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: columns), spacing: spacing) {
            ForEach(items) { item in
                cell(item)
            }
        }
        #endif
    }

    // MARK: - Private Variables

    private let items: [Item]
    private let columns: Int
    private let spacing: CGFloat
    private let cell: (Item) -> Cell
}
