// The UIKit list is the iOS one: SwiftUI can't reorder whole sections on iOS 17/18 (ADR 0082).
#if os(iOS)
import CoreUtilities
import UIKit

/// Drives the custom whole-section drag reorder for the categories list.
///
/// UIKit has no native whole-section reorder, so this floats a snapshot of the pressed root's
/// section on a long-press and reorders sections live (animated `moveSection` on the shared
/// diffable data source) so neighbors reflow to make room. Owned by `CategoriesListView.Coordinator`,
/// which keeps the view model in sync via the `onMoveSection` / `onDragEnded` callbacks.
final class SectionDragController: NSObject, UIGestureRecognizerDelegate {

    // MARK: - Public Variables

    /// Whether a section drag is currently in progress.
    var isDragging: Bool { draggingSectionId != nil }

    // MARK: - Constructors

    init(
        collectionView: UICollectionView,
        dataSource: UICollectionViewDiffableDataSource<String, String>,
        isEditing: @escaping () -> Bool,
        onMoveSection: @escaping (Int, Int) -> Void,
        onDragEnded: @escaping () -> Void
    ) {
        self.collectionView = collectionView
        self.dataSource = dataSource
        self.isEditing = isEditing
        self.onMoveSection = onMoveSection
        self.onDragEnded = onDragEnded
        super.init()
        collectionView.addGestureRecognizer(longPress)
    }

    // MARK: - Public Methods

    /// Enables/disables the drag gesture (the list enables it only in edit mode).
    func setEnabled(_ enabled: Bool) {
        longPress.isEnabled = enabled
    }

    /// Whether `itemId` belongs to the section being dragged.
    ///
    /// Its cell and separators are hidden in favor of the floating snapshot while its slot stays reserved as
    /// the gap.
    func isDraggingItem(_ itemId: String) -> Bool {
        draggingItemIds.contains(itemId)
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === longPress, isEditing() else { return false }
        let location = longPress.location(in: collectionView)
        guard let indexPath = collectionView.indexPathForItem(at: location) else { return false }
        let isRoot = indexPath.item == Constants.rootItemIndex // only roots start a section drag
        if isRoot { liftFeedback.prepare() } // warm the engine so the lift thunk is crisp
        return isRoot
    }

    // MARK: - Private Variables

    private let collectionView: UICollectionView
    private let dataSource: UICollectionViewDiffableDataSource<String, String>
    private let isEditing: () -> Bool
    private let onMoveSection: (Int, Int) -> Void
    private let onDragEnded: () -> Void

    private var draggingSectionId: String?
    private var dragStartIndex: Int?
    private var dragStartFrame: CGRect = .null
    private var dragSnapshot: UIView?
    private var dragTouchOffsetY: CGFloat = 0
    /// Item identifiers of the section being drag-reordered; empty when no drag is in progress.
    private var draggingItemIds: Set<String> = []

    // Haptics mirroring the system's child-reorder feel: a thunk when the section lifts and a
    // selection tick each time a neighbor reflows past it.
    private let liftFeedback = UIImpactFeedbackGenerator(style: .medium)
    private let moveFeedback = UISelectionFeedbackGenerator()

    private lazy var longPress: UILongPressGestureRecognizer = {
        let gesture = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        gesture.delegate = self
        gesture.minimumPressDuration = Constants.longPressDuration // beat list scroll / sheet resize
        gesture.isEnabled = false
        return gesture
    }()

    // MARK: - Private Methods

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            let location = gesture.location(in: collectionView)
            guard let indexPath = collectionView.indexPathForItem(at: location),
                  indexPath.item == Constants.rootItemIndex
            else { return }
            beginSectionDrag(at: indexPath.section, touchY: location.y)
        case .changed:
            updateSectionDrag(touchY: gesture.location(in: collectionView).y)
        case .ended:
            endSectionDrag(cancelled: false)
        case .cancelled, .failed:
            endSectionDrag(cancelled: true)
        default:
            break
        }
    }

    private func beginSectionDrag(at section: Int, touchY: CGFloat) {
        guard draggingSectionId == nil else { return } // ignore a re-entrant press mid-drag
        let ids = sectionIds
        guard ids.indices.contains(section) else { return }
        let sectionId = ids[section]
        let frame = sectionFrame(at: section)
        guard !frame.isNull, let container = makeDraggableSnapshot(of: frame) else {
            Logger.shared.warning("Section drag aborted: could not snapshot section \(sectionId)")
            return
        }

        draggingSectionId = sectionId
        dragStartIndex = section
        dragStartFrame = frame
        dragTouchOffsetY = touchY - frame.origin.y
        draggingItemIds = Set(dataSource.snapshot().itemIdentifiers(inSection: sectionId))

        collectionView.addSubview(container)
        dragSnapshot = container

        collectionView.isScrollEnabled = false
        hideDraggedCells()
        // Re-run the separator handler so the dragged section's separators hide immediately
        // (item frames are unchanged, so nothing reflows visibly).
        collectionView.collectionViewLayout.invalidateLayout()
        // Section detached: thunk now, and warm up the tick generator for the first reflow.
        liftFeedback.impactOccurred()
        moveFeedback.prepare()
        animateLift(container)
    }

    private func updateSectionDrag(touchY: CGFloat) {
        guard let snapshotView = dragSnapshot, let draggingId = draggingSectionId else { return }
        snapshotView.frame.origin.y = touchY - dragTouchOffsetY

        let proposed = proposedIndex(forCenterY: snapshotView.frame.midY, draggingId: draggingId)
        guard let current = currentIndex(of: draggingId), proposed != current else { return }
        moveSection(draggingId, toIndex: proposed)
    }

    private func endSectionDrag(cancelled: Bool) {
        guard let draggingId = draggingSectionId, let start = dragStartIndex else { return }
        collectionView.isScrollEnabled = true

        if cancelled {
            // System cancelled the gesture (call, alert, system swipe): put the section back where
            // it started and persist nothing.
            moveSection(draggingId, toIndex: start, haptic: false)
        } else {
            liftFeedback.impactOccurred() // thunk on release, matching the lift
        }

        let finalIndex = currentIndex(of: draggingId)
        let targetFrame = cancelled ? dragStartFrame : sectionFrame(forSectionId: draggingId)
        let snapshotView = dragSnapshot

        dragSnapshot = nil
        dragStartIndex = nil

        UIView.animate(withDuration: Constants.animationDuration, animations: {
            if !targetFrame.isNull { snapshotView?.frame = targetFrame }
            snapshotView?.transform = .identity
            snapshotView?.layer.shadowOpacity = 0
        }, completion: { [weak self] _ in
            guard let self else { return }
            snapshotView?.removeFromSuperview()
            draggingSectionId = nil
            showAllCells()
            onDragEnded() // the list re-syncs from the view model (order now matches the data source)
        })

        if !cancelled, let finalIndex, start != finalIndex {
            onMoveSection(start, finalIndex)
        }
    }

    private func moveSection(_ sectionId: String, toIndex: Int, haptic: Bool = true) {
        var snapshot = dataSource.snapshot()
        let others = snapshot.sectionIdentifiers.filter { $0 != sectionId }
        guard !others.isEmpty else { return }
        if toIndex < others.count {
            snapshot.moveSection(sectionId, beforeSection: others[toIndex])
        } else {
            snapshot.moveSection(sectionId, afterSection: others[others.count - 1])
        }
        dataSource.apply(snapshot, animatingDifferences: true) { [weak self] in
            self?.hideDraggedCells()
        }
        guard haptic else { return }
        // A neighbor just reflowed past the dragged section: tick, then re-arm for the next.
        moveFeedback.selectionChanged()
        moveFeedback.prepare()
    }

    // MARK: - Snapshot & animation

    /// Builds the floating card: a rounded-clipped snapshot of `frame` inside an unclipped,
    /// shadowed container (masking the snapshot would otherwise clip the shadow too).
    private func makeDraggableSnapshot(of frame: CGRect) -> UIView? {
        guard let snapshotView = collectionView.resizableSnapshotView(
            from: frame,
            afterScreenUpdates: false,
            withCapInsets: .zero
        ) else { return nil }

        let container = UIView(frame: frame)
        snapshotView.frame = container.bounds
        snapshotView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        snapshotView.layer.cornerRadius = Constants.cardCornerRadius
        snapshotView.layer.cornerCurve = .continuous
        snapshotView.layer.masksToBounds = true
        container.addSubview(snapshotView)

        // raw-color: a lifted card's shadow; shadows are black effects, not color tokens (semantic/effects).
        container.layer.shadowColor = UIColor.black.cgColor
        container.layer.shadowOffset = Constants.shadowOffset
        container.layer.shadowRadius = Constants.shadowRadius
        container.layer.shadowPath = UIBezierPath(
            roundedRect: container.bounds,
            cornerRadius: Constants.cardCornerRadius
        ).cgPath
        return container
    }

    private func animateLift(_ container: UIView) {
        UIView.animate(withDuration: Constants.animationDuration) {
            container.transform = CGAffineTransform(scaleX: Constants.liftScale, y: Constants.liftScale)
            container.layer.shadowOpacity = Constants.shadowOpacity
        }
    }

    // MARK: - Hiding the dragged section's cells (its empty card stays as the reserved gap)

    private func hideDraggedCells() {
        for cell in collectionView.visibleCells {
            guard let indexPath = collectionView.indexPath(for: cell),
                  let id = dataSource.itemIdentifier(for: indexPath)
            else { continue }
            cell.isHidden = draggingItemIds.contains(id)
        }
    }

    private func showAllCells() {
        draggingItemIds.removeAll()
        for cell in collectionView.visibleCells {
            cell.isHidden = false
        }
    }

    // MARK: - Geometry / lookup helpers

    /// Current section identifiers in layout order (section index == array index).
    private var sectionIds: [String] { dataSource.snapshot().sectionIdentifiers }

    /// Full section order index where the dragged section should sit given its center Y.
    private func proposedIndex(forCenterY centerY: CGFloat, draggingId: String) -> Int {
        var index = 0
        for (i, id) in sectionIds.enumerated() where id != draggingId {
            if sectionFrame(at: i).midY < centerY {
                index += 1
            } else {
                break
            }
        }
        return index
    }

    private func sectionFrame(at section: Int) -> CGRect {
        let count = collectionView.numberOfItems(inSection: section)
        var frame = CGRect.null
        for item in 0..<count {
            if let attributes = collectionView.layoutAttributesForItem(at: IndexPath(item: item, section: section)) {
                frame = frame.union(attributes.frame)
            }
        }
        return frame
    }

    private func sectionFrame(forSectionId id: String) -> CGRect {
        guard let index = currentIndex(of: id) else { return .null }
        return sectionFrame(at: index)
    }

    private func currentIndex(of sectionId: String) -> Int? {
        sectionIds.firstIndex(of: sectionId)
    }

    // MARK: - Constants

    private enum Constants {
        static let rootItemIndex = 0
        static let longPressDuration: TimeInterval = 0.2
        static let animationDuration: TimeInterval = 0.2
        static let cardCornerRadius: CGFloat = 26
        static let liftScale: CGFloat = 1.02
        static let shadowOpacity: Float = 0.2
        static let shadowRadius: CGFloat = 8
        static let shadowOffset = CGSize(width: 0, height: 4)
    }
}
#endif
