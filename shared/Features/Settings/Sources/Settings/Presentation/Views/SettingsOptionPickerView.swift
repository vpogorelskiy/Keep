import Assets
import CoreUI
import SwiftUI

/// A single-choice list for a settings value: one row per option, a checkmark on the selected one.
public struct SettingsOptionPickerView<Option: Identifiable & Hashable>: View {
    // MARK: - Constructors

    /// - Parameters:
    ///   - title: Navigation title.
    ///   - options: Options in display order.
    ///   - selected: The currently selected option.
    ///   - optionTitle: Primary text of a row.
    ///   - optionSubtitle: Optional secondary text of a row.
    ///   - optionIdentifier: Accessibility identifier of a row.
    ///   - onSelect: Called with the tapped option.
    public init(
        title: String,
        options: [Option],
        selected: Option,
        optionTitle: @escaping (Option) -> String,
        optionSubtitle: @escaping (Option) -> String? = { _ in nil },
        optionIdentifier: @escaping (Option) -> String,
        onSelect: @escaping (Option) -> Void
    ) {
        self.title = title
        self.options = options
        self.selected = selected
        self.optionTitle = optionTitle
        self.optionSubtitle = optionSubtitle
        self.optionIdentifier = optionIdentifier
        self.onSelect = onSelect
    }

    // MARK: - Body

    public var body: some View {
        List {
            ForEach(options) { option in
                optionRow(option)
                    .systemListRowBackground()
            }
        }
        .systemListBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Private Variables

    private let title: String
    private let options: [Option]
    private let selected: Option
    private let optionTitle: (Option) -> String
    private let optionSubtitle: (Option) -> String?
    private let optionIdentifier: (Option) -> String
    private let onSelect: (Option) -> Void

    // MARK: - Private Methods

    @ViewBuilder
    private func optionRow(_ option: Option) -> some View {
        Button {
            onSelect(option)
        } label: {
            HStack(spacing: Spacing.md) {
                VStack(alignment: .leading, spacing: Constants.subtitleSpacing) {
                    Text(optionTitle(option))
                        .font(AppFonts.body)
                        .foregroundColor(AppColors.Text.primary)

                    if let subtitle = optionSubtitle(option) {
                        Text(subtitle)
                            .font(AppFonts.caption)
                            .foregroundColor(AppColors.Text.secondary)
                    }
                }

                Spacer()

                if option == selected {
                    Image(icon: Icons.Common.success, weight: .bold)
                        .scaledFont(size: Constants.checkmarkSize, weight: .bold)
                        .foregroundColor(AppColors.Text.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(optionIdentifier(option))
        .accessibilityAddTraits(option == selected ? .isSelected : [])
    }

    /// Computed: static stored properties are not supported in generic types.
    private enum Constants {
        static var subtitleSpacing: CGFloat { 2 }
        static var checkmarkSize: CGFloat { 16 }
    }
}
