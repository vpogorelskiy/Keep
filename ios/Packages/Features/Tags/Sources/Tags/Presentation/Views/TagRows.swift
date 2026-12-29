import Assets
import CoreUI
import SwiftUI

/// A tag's name with a trailing value (count, "Unused") or checkmark. At accessibility text sizes
/// the trailing part moves under the name instead of squeezing it.
struct TagRowLabel: View {
    // MARK: - Constructors

    init(
        name: String,
        value: String? = nil,
        isSelected: Bool = false
    ) {
        self.name = name
        self.value = value
        self.isSelected = isSelected
    }

    // MARK: - UI Structure

    var body: some View {
        Group {
            if stacksTrailing {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    nameText
                    trailing
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Spacing.xs) {
                    nameText
                    Spacer(minLength: Spacing.xs)
                    trailing
                }
            }
        }
        // The list row gives the 44 pt minimum height.
        .contentShape(Rectangle())
    }

    private var nameText: some View {
        Text(name)
            .font(AppFonts.body)
            .foregroundStyle(AppColors.Text.primary)
    }

    @ViewBuilder private var trailing: some View {
        if let value {
            Text(value)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.secondary)
        }
        if isSelected {
            Image(icon: Icons.Tags.selected, weight: .bold)
                .font(AppFonts.body.weight(.semibold))
                .foregroundStyle(AppColors.accent)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Private Variables

    #if os(Android)
    /// SkipUI has no `dynamicTypeSize`; the name wraps next to the trailing part instead.
    private let stacksTrailing = false
    #else
    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize
    private var stacksTrailing: Bool { dynamicTypeSize.isAccessibilitySize }
    #endif
    private let name: String
    private let value: String?
    private let isSelected: Bool
}

/// "+ Add “road trip”": the first row while searching when no tag has exactly the typed name.
struct TagAddRow: View {
    // MARK: - Constructors

    init(
        name: String,
        action: @escaping () -> Void
    ) {
        self.name = name
        self.action = action
    }

    // MARK: - UI Structure

    var body: some View {
        Button(action: action) {
            Label {
                Text(Strings.Tags.addRow(name))
                    .font(AppFonts.body)
            } icon: {
                Image(icon: Icons.Tags.add, weight: .bold)
                    .font(AppFonts.body.weight(.semibold))
            }
            .foregroundStyle(AppColors.accent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(AppColors.Background.surfaceRaised)
        .accessibilityIdentifier(UITestIdentifiers.Tags.addRow)
    }

    // MARK: - Private Variables

    private let name: String
    private let action: () -> Void
}
