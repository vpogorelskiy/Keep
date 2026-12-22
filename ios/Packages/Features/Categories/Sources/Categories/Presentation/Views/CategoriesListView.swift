// The UIKit list is the iOS one: SwiftUI can't reorder whole sections on iOS 17/18 (ADR 0082).
#if os(iOS)
import Assets
import CoreUI
import SwiftUI
import UIKit

/// UIKit-backed categories list (`UICollectionView`, plain list layout with custom card backgrounds).
///
/// SwiftUI can't reorder whole sections or confine a child drag on iOS 17/18, and UIKit has no
/// native whole-section reorder either. So:
/// - each root is a section containing the root row + its children. A root with subcategories is
///   its own card; consecutive leaf roots share one card outside reorder mode;
/// - **children** reorder natively (diffable `reorderingHandlers`), clamped to their section;
/// - **whole sections** reorder via `SectionDragController`, a custom long-press that floats a
///   snapshot of the section and moves sections live so neighbors reflow to make room.
///
/// `CategoriesViewModel` stays the source of truth; moves/deletes flow back through the callbacks.
struct CategoriesListView: UIViewRepresentable {
    // MARK: - Public Variables

    let sections: [CategorySectionViewModel]
    let isEditing: Bool
    let searchText: String
    let onSearchChanged: (String) -> Void
    let allowsDeletion: Bool
    let collapsedIds: Set<String>
    let onToggleCollapsed: (String) -> Void
    let onSelect: (String) -> Void
    let onDelete: (String) -> Void
    /// Reorder whole root sections (indices into `sections`).
    let onMoveSection: (Int, Int) -> Void
    /// Reorder children within one section (indices into that section's `children`).
    let onMoveChild: (String, Int, Int) -> Void
    let identifiers: CategoriesListIdentifiers

    // MARK: - Public Methods

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UICollectionView {
        context.coordinator.connect()
    }

    func updateUIView(_ collectionView: UICollectionView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.apply(sections: sections, isEditing: isEditing)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UICollectionViewDelegate, UISearchBarDelegate {
        // MARK: - Public Variables

        fileprivate(set) var parent: CategoriesListView

        // MARK: - Constructors

        init(_ parent: CategoriesListView) {
            self.parent = parent
        }

        // MARK: - Public Methods

        /// Builds (lazily) and returns the fully wired collection view for `makeUIView`.
        func connect() -> UICollectionView {
            _ = dataSource            // builds the collection view + data source
            _ = sectionDragController // attaches the whole-section drag gesture
            collectionView.contentOffset.y = -Constants.searchHeaderHeight
            return collectionView
        }

        /// Applies `sections` to the data source and syncs edit mode. A no-op mid-drag, since the
        /// drag mutates the data source directly and re-syncs on release.
        func apply(sections: [CategorySectionViewModel], isEditing: Bool) {
            guard !sectionDragController.isDragging else { return }

            let editingChanged = self.isEditing != isEditing
            self.isEditing = isEditing
            searchBar.isHidden = isEditing
            if searchBar.text != parent.searchText {
                searchBar.text = parent.searchText
            }
            collectionView.contentInset.top = isEditing ? 0 : Constants.searchHeaderHeight
            if editingChanged {
                searchBar.resignFirstResponder()
                if collectionView.contentOffset.y <= 0 {
                    collectionView.setContentOffset(
                        CGPoint(x: 0, y: isEditing ? 0 : -Constants.searchHeaderHeight),
                        animated: false
                    )
                }
            }
            self.sections = sections
            collectionView.backgroundView = sections.isEmpty && !parent.searchText.isEmpty ? makeNoResultsLabel() : nil
            rebuildLookups()

            var snapshot = NSDiffableDataSourceSnapshot<String, String>()
            for section in sections {
                snapshot.appendSections([section.id])
                snapshot.appendItems(visibleRows(of: section).map(\.id), toSection: section.id)
            }
            // Re-render every surviving row: a diffable data source won't re-run the cell provider
            // for an unchanged identifier, and renames, icons and collapse state keep the id.
            if hasApplied {
                let previousIds = Set(dataSource.snapshot().itemIdentifiers)
                let changed = snapshot.itemIdentifiers.filter { previousIds.contains($0) }
                if !changed.isEmpty { snapshot.reconfigureItems(changed) }
            }
            dataSource.apply(snapshot, animatingDifferences: hasApplied)
            hasApplied = true

            collectionView.collectionViewLayout.invalidateLayout()
            if editingChanged {
                collectionView.isEditing = isEditing
                sectionDragController.setEnabled(isEditing)
                reconfigureVisibleAccessories()
            }
        }

        func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
            parent.onSearchChanged(searchText)
        }

        func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
            searchBar.resignFirstResponder()
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            layoutSearchBar(width: scrollView.bounds.width)
        }

        // MARK: - UICollectionViewDelegate

        func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
            collectionView.deselectItem(at: indexPath, animated: true)
            guard let id = dataSource.itemIdentifier(for: indexPath) else { return }
            guard !isEditing else { return }
            parent.onSelect(id)
        }

        func collectionView(
            _ collectionView: UICollectionView,
            willDisplay cell: UICollectionViewCell,
            forItemAt indexPath: IndexPath
        ) {
            guard let id = dataSource.itemIdentifier(for: indexPath) else { return }
            cell.isHidden = sectionDragController.isDraggingItem(id)
        }

        /// Clamps a child reorder to its source section (and never above the root at item 0).
        func collectionView(
            _ collectionView: UICollectionView,
            targetIndexPathForMoveOfItemFromOriginalIndexPath originalIndexPath: IndexPath,
            atCurrentIndexPath currentIndexPath: IndexPath,
            toProposedIndexPath proposedIndexPath: IndexPath
        ) -> IndexPath {
            let section = originalIndexPath.section
            if proposedIndexPath.section != section {
                let count = collectionView.numberOfItems(inSection: section)
                let row = proposedIndexPath.section < section
                    ? Constants.firstChildItemIndex
                    : max(Constants.firstChildItemIndex, count - 1)
                return IndexPath(item: row, section: section)
            }
            if proposedIndexPath.item < Constants.firstChildItemIndex {
                return IndexPath(item: Constants.firstChildItemIndex, section: section)
            }
            return proposedIndexPath
        }

        // MARK: - Private Variables

        private var isEditing = false
        private var hasApplied = false
        private var sections: [CategorySectionViewModel] = []
        private var rowsById: [String: CategoryRowViewModel] = [:]
        private var rootIds: Set<String> = []

        private lazy var searchBar: UISearchBar = {
            let bar = UISearchBar()
            bar.searchBarStyle = .minimal
            bar.placeholder = Strings.Categories.search
            bar.searchTextField.accessibilityIdentifier = UITestIdentifiers.Categories.searchField
            bar.delegate = self
            return bar
        }()

        private lazy var collectionView: UICollectionView = makeCollectionView()
        private lazy var dataSource: UICollectionViewDiffableDataSource<String, String> = makeDataSource()
        private lazy var sectionDragController: SectionDragController = makeSectionDragController()

        // MARK: - Constants

        private enum Constants {
            static let firstChildItemIndex = 1               // item 0 is the root; children start at 1
            static let searchHeaderHeight: CGFloat = 48      // the search bar above the first card
            static let searchBarHeight: CGFloat = 44
            static let searchBarInset: CGFloat = 8           // the minimal search bar's own padding
            static let separatorInset: CGFloat = 60          // separators start under the name
            static let swipeCloseDelay: TimeInterval = 0.35
        }
    }
}

// MARK: - Coordinator Private Methods

private extension CategoriesListView.Coordinator {
        func makeCollectionView() -> UICollectionView {
            let view = CategoriesCollectionView(frame: .zero, collectionViewLayout: makeLayout())
            view.onLayout = { [weak self, weak view] in
                guard let self, let view else { return }
                self.layoutSearchBar(width: view.bounds.width)
            }
            // Raised cards on the sheet background, as in the other Calm Native lists.
            view.backgroundColor = UIColor(AppColors.Background.sheet)
            view.contentInset.bottom = Spacing.md
            view.contentInset.top = Constants.searchHeaderHeight
            view.addSubview(searchBar)
            view.keyboardDismissMode = .onDrag
            view.allowsSelectionDuringEditing = true
            view.accessibilityIdentifier = parent.identifiers.list
            view.delegate = self
            return view
        }

        func makeLayout() -> UICollectionViewLayout {
            var config = UICollectionLayoutListConfiguration(appearance: .plain)
            config.backgroundColor = .clear
            // Separators are drawn by the list layout (not inside the cell), so hiding a dragged
            // cell leaves its separators behind. Hide them for the dragged section's items too.
            config.itemSeparatorHandler = { [weak self] indexPath, defaultConfig in
                var separator = defaultConfig
                separator.topSeparatorVisibility = .hidden
                separator.bottomSeparatorInsets = NSDirectionalEdgeInsets(top: 0, leading: Constants.separatorInset, bottom: 0, trailing: 0)
                guard let self, let id = dataSource.itemIdentifier(for: indexPath) else { return separator }
                if corners(for: id).contains(.layerMinXMaxYCorner) || sectionDragController.isDraggingItem(id) {
                    separator.bottomSeparatorVisibility = .hidden
                }
                return separator
            }
            config.trailingSwipeActionsConfigurationProvider = { [weak self] indexPath in
                guard let self, parent.allowsDeletion, !isEditing,
                      let id = dataSource.itemIdentifier(for: indexPath) else { return nil }
                let action = UIContextualAction(style: .destructive, title: Strings.Common.delete) { [weak self] _, _, done in
                    done(true)
                    // Let UIKit close the swipe actions before presenting the sheet; otherwise
                    // the first tap after cancelling only dismisses the still-open swipe.
                    DispatchQueue.main.asyncAfter(deadline: .now() + Constants.swipeCloseDelay) { [weak self] in
                        self?.parent.onDelete(id)
                    }
                }
                let actions = UISwipeActionsConfiguration(actions: [action])
                actions.performsFirstActionWithFullSwipe = false
                return actions
            }
            return UICollectionViewCompositionalLayout { [weak self] index, environment in
                let section = NSCollectionLayoutSection.list(using: config, layoutEnvironment: environment)
                let joined = self?.joinsPreviousSection(index) ?? false
                section.contentInsets = NSDirectionalEdgeInsets(
                    top: joined ? 0 : Spacing.md,
                    leading: Spacing.md,
                    bottom: 0,
                    trailing: Spacing.md
                )
                return section
            }
        }

        func makeDataSource() -> UICollectionViewDiffableDataSource<String, String> {
            typealias Registration = UICollectionView.CellRegistration<UICollectionViewListCell, String>
            let cellRegistration = Registration { [weak self] cell, _, itemId in
                guard let self, let row = rowsById[itemId] else { return }
                cell.contentConfiguration = UIHostingConfiguration {
                    CategoryRow(
                        viewModel: row,
                        subcategoryCount: self.sections.first { $0.id == itemId }?.children.count ?? 0,
                        isCollapsed: self.parent.collapsedIds.contains(itemId),
                        showsCollapse: self.showsCollapse(itemId: itemId)
                    ) { [weak self] in
                        self?.parent.onToggleCollapsed(itemId)
                    }
                }
                .margins(.vertical, 0)
                .margins(.horizontal, Spacing.sm)
                .minSize(width: 0, height: 0)
                cell.backgroundConfiguration = cardBackground(for: itemId)
                cell.accessibilityIdentifier = parent.identifiers.row(row.name)
                cell.accessories = accessories(forItemId: itemId)
            }

            let dataSource = UICollectionViewDiffableDataSource<String, String>(
                collectionView: collectionView
            ) { collectionView, indexPath, itemId in
                collectionView.dequeueConfiguredReusableCell(
                    using: cellRegistration,
                    for: indexPath,
                    item: itemId
                )
            }

            // Native child reorder (roots excluded); confined to the section by the delegate clamp.
            dataSource.reorderingHandlers.canReorderItem = { [weak self] itemId in
                guard let self else { return false }
                return isEditing && !rootIds.contains(itemId)
            }
            dataSource.reorderingHandlers.didReorder = { [weak self] transaction in
                self?.handleChildReorder(transaction)
            }
            return dataSource
        }

        func makeSectionDragController() -> SectionDragController {
            SectionDragController(
                collectionView: collectionView,
                dataSource: dataSource,
                isEditing: { [weak self] in self?.isEditing ?? false },
                onMoveSection: { [weak self] from, to in self?.parent.onMoveSection(from, to) },
                onDragEnded: { [weak self] in self?.resyncAfterDrag() }
            )
        }

        /// Re-sync from the view model after a drag; its order now matches the data source. Uses the
        /// parent's latest `isEditing` in case edit mode toggled during the drag.
        func resyncAfterDrag() {
            apply(sections: parent.sections, isEditing: parent.isEditing)
        }

        func rebuildLookups() {
            rowsById.removeAll(keepingCapacity: true)
            rootIds.removeAll(keepingCapacity: true)
            for section in sections {
                rowsById[section.root.id] = section.root
                rootIds.insert(section.root.id)
                for child in section.children {
                    rowsById[child.id] = child
                }
            }
        }

        /// Reorder mode has grips only. Deletion stays in normal-mode swipe actions.
        func accessories(forItemId itemId: String) -> [UICellAccessory] {
            guard isEditing else { return [] }
            guard rootIds.contains(itemId) else { return [.reorder(displayed: .always)] }
            let grip = UIImageView(image: UIImage(icon: Icons.Categories.reorderGrip))
            grip.tintColor = .tertiaryLabel
            let configuration = UICellAccessory.CustomViewConfiguration(
                customView: grip,
                placement: .trailing(displayed: .always)
            )
            return [.customView(configuration: configuration)]
        }

        /// Leaf roots keep independent diffable sections for whole-section dragging while their
        /// adjacent backgrounds join into one visual card outside reorder mode.
        func joinsPreviousSection(_ index: Int) -> Bool {
            !isEditing && index > 0 && sections.indices.contains(index) &&
            sections[index].children.isEmpty && sections[index - 1].children.isEmpty
        }

        func corners(for id: String) -> CACornerMask {
            guard let index = sections.firstIndex(where: { $0.rows.contains { $0.id == id } }) else { return [] }
            let section = sections[index]
            let visible = visibleRows(of: section)
            var corners: CACornerMask = []
            if visible.first?.id == id && !joinsPreviousSection(index) {
                corners.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner])
            }
            if visible.last?.id == id && !joinsPreviousSection(index + 1) {
                corners.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner])
            }
            return corners
        }

        func reconfigureVisibleAccessories() {
            for cell in collectionView.visibleCells {
                guard let listCell = cell as? UICollectionViewListCell,
                      let indexPath = collectionView.indexPath(for: cell),
                      let itemId = dataSource.itemIdentifier(for: indexPath)
                else { continue }
                listCell.accessories = accessories(forItemId: itemId)
            }
        }

        func handleChildReorder(_ transaction: NSDiffableDataSourceTransaction<String, String>) {
            guard let sectionTx = transaction.sectionTransactions.first else { return }
            let sectionId = sectionTx.sectionIdentifier
            let before = Array(transaction.initialSnapshot.itemIdentifiers(inSection: sectionId).dropFirst())
            let after = Array(transaction.finalSnapshot.itemIdentifiers(inSection: sectionId).dropFirst())
            guard let move = Self.singleMove(before: before, after: after) else { return }
            parent.onMoveChild(sectionId, move.from, move.to)
        }

        /// Returns the single element move (child-relative indices) between two orderings, if any.
        static func singleMove(before: [String], after: [String]) -> (from: Int, to: Int)? {
            guard before.count == after.count, before != after else { return nil }
            let differing = (0..<before.count).filter { before[$0] != after[$0] }
            guard let lo = differing.first, let hi = differing.last else { return nil }
            if after[hi] == before[lo] { return (lo, hi) } // moved down
            if after[lo] == before[hi] { return (hi, lo) } // moved up
            return (lo, hi)
        }

        func layoutSearchBar(width: CGFloat) {
            searchBar.frame = CGRect(
                x: Constants.searchBarInset,
                y: -Constants.searchHeaderHeight,
                width: max(0, width - 2 * Constants.searchBarInset),
                height: Constants.searchBarHeight
            )
        }

        func makeNoResultsLabel() -> UILabel {
            let label = UILabel()
            label.text = Strings.Categories.noSearchResults
            label.textAlignment = .center
            label.font = .preferredFont(forTextStyle: .body)
            label.textColor = UIColor(AppColors.Text.secondary)
            return label
        }

        func visibleRows(of section: CategorySectionViewModel) -> [CategoryRowViewModel] {
            parent.collapsedIds.contains(section.id) ? [section.root] : section.rows
        }

        /// Collapse chevrons show on roots while browsing, not in reorder mode or search results.
        func showsCollapse(itemId: String) -> Bool {
            !isEditing
                && parent.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && rootIds.contains(itemId)
        }

        /// A card is one section, or a run of leaf roots: only the outer corners of its first and last
        /// visible rows are rounded.
        func cardBackground(for itemId: String) -> UIBackgroundConfiguration {
            var background = UIBackgroundConfiguration.clear()
            let surface = UIView()
            surface.backgroundColor = UIColor(AppColors.Background.surfaceRaised)
            surface.layer.cornerRadius = CornerRadius.card
            surface.layer.maskedCorners = corners(for: itemId)
            background.customView = surface
            return background
        }
}

/// Accessibility identifiers of a categories list. The deletion destination picker is pushed over the
/// Categories list, which stays in the accessibility tree, so its rows need identifiers of their own.
struct CategoriesListIdentifiers {
    // MARK: - Public Variables

    static let standard = CategoriesListIdentifiers(
        list: UITestIdentifiers.Categories.list,
        row: UITestIdentifiers.Categories.row(name:)
    )
    static let deletionDestination = CategoriesListIdentifiers(
        list: UITestIdentifiers.Categories.destinationList,
        row: UITestIdentifiers.Categories.destinationRow(name:)
    )

    let list: String
    let row: (String) -> String
}

/// The search header follows rotations and size changes even when the list does not scroll.
private final class CategoriesCollectionView: UICollectionView {
    // MARK: - Public Variables

    var onLayout: (() -> Void)?

    // MARK: - Public Methods

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}
#endif
