import Assets
import CoreUI
import SwiftUI

/// Content hosted by UIKit; selection, swipe and drag stay with the collection view.
public struct CategoryRow: View {
    // MARK: - Constructors

    public init(
        viewModel: CategoryRowViewModel,
        subcategoryCount: Int = 0,
        isCollapsed: Bool = false,
        showsCollapse: Bool = false,
        onToggleCollapsed: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.subcategoryCount = subcategoryCount
        self.isCollapsed = isCollapsed
        self.showsCollapse = showsCollapse
        self.onToggleCollapsed = onToggleCollapsed
    }

    // MARK: - UI Structure

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            CategoryIconView(
                iconId: viewModel.icon ?? Icons.Categories.default,
                size: isRoot ? .medium : .small,
                on: .raised
            )
            VStack(alignment: .leading, spacing: Constants.titleSpacing) {
                Text(viewModel.name)
                    .font(isRoot ? AppFonts.bodyEmphasized : AppFonts.body)
                    .foregroundStyle(AppColors.Text.primary)
                if isCollapsed && subcategoryCount > 0 {
                    Text(Strings.Categories.subcategoryCount(subcategoryCount))
                        .font(AppFonts.caption)
                        .foregroundStyle(AppColors.Text.secondary)
                }
            }
            Spacer(minLength: 0)
            if showsCollapse && subcategoryCount > 0 {
                collapseButton
            }
        }
        .padding(.leading, isRoot ? 0 : Constants.childIndent)
        .frame(minHeight: isRoot ? Size.row : Size.touchTarget)
    }

    private var collapseButton: some View {
        Button(action: onToggleCollapsed) {
            Image(systemName: Icons.Categories.chevronDown)
                .rotationEffect(.degrees(isCollapsed ? 0 : Constants.expandedRotation))
                .font(AppFonts.captionEmphasized)
                .foregroundStyle(AppColors.Text.tertiary)
                .frame(width: Constants.collapseButtonWidth, height: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Strings.Categories.subcategoryCount(subcategoryCount))
        .accessibilityValue(isCollapsed ? Strings.Categories.collapsed : Strings.Categories.expanded)
        .accessibilityIdentifier(UITestIdentifiers.Categories.collapse(id: viewModel.id))
    }

    // MARK: - Private Variables

    private let viewModel: CategoryRowViewModel
    private let subcategoryCount: Int
    private let isCollapsed: Bool
    private let showsCollapse: Bool
    private let onToggleCollapsed: () -> Void

    private var isRoot: Bool {
        viewModel.level == 0
    }

    // MARK: - Constants

    private enum Constants {
        static let titleSpacing: CGFloat = 2
        /// Child rows line up their icon with the root's title.
        static let childIndent: CGFloat = 48
        static let collapseButtonWidth: CGFloat = 32
        static let expandedRotation: Double = 180
    }
}
