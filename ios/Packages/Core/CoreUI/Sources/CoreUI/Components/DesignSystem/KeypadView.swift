import Assets
import SwiftUI

/// A key on the amount keypad.
public enum KeypadKey: Equatable, Sendable {
    case digit(Int)
    case decimalSeparator
    case delete
}

#if !os(Android)
/// The app's amount keypad (Add Transaction, Add Category, Receipt Total). It only emits keys;
/// building the amount is up to the caller. Digit keys are filled; "." and delete have no fill so
/// they read as function keys.
public struct KeypadView: View {
    private let decimalSeparator: String
    private let deleteLabel: String
    private let onKey: (KeypadKey) -> Void

    /// - Parameters:
    ///   - decimalSeparator: the locale's separator, e.g. "." or ",".
    ///   - deleteLabel: VoiceOver label for the delete key.
    public init(decimalSeparator: String, deleteLabel: String, onKey: @escaping (KeypadKey) -> Void) {
        self.decimalSeparator = decimalSeparator
        self.deleteLabel = deleteLabel
        self.onKey = onKey
    }

    public var body: some View {
        Grid(horizontalSpacing: Constants.spacing, verticalSpacing: Constants.spacing) {
            ForEach(Constants.digitRows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { digit in
                        key(.digit(digit), identifier: UITestIdentifiers.Keypad.key("\(digit)")) { Text("\(digit)") }
                    }
                }
            }
            GridRow {
                key(.decimalSeparator, identifier: UITestIdentifiers.Keypad.decimalSeparator) { Text(decimalSeparator) }
                key(.digit(0), identifier: UITestIdentifiers.Keypad.key("0")) { Text("0") }
                key(.delete, identifier: UITestIdentifiers.Keypad.delete) {
                    Image(systemName: Icons.DesignSystem.keypadDelete)
                        .accessibilityLabel(deleteLabel)
                }
            }
        }
    }

    private enum Constants {
        static let digitRows: [[Int]] = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
        static let spacing: CGFloat = 4
        static let keyHeight: CGFloat = 46
    }
}

// MARK: - Private Methods

private extension KeypadView {
    func key<Label: View>(
        _ key: KeypadKey,
        identifier: String,
        @ViewBuilder label: () -> Label
    ) -> some View {
        let isDigit = if case .digit = key { true } else { false }
        return Button {
            onKey(key)
        } label: {
            label()
                .font(AppFonts.keypadDigit)
                .foregroundStyle(AppColors.Text.primary)
                .frame(maxWidth: .infinity, minHeight: Constants.keyHeight)
                .background(
                    isDigit ? AppColors.Background.surfaceRaised : Color.clear,
                    in: RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
                )
                .contentShape(RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

#if !os(Android)
#Preview {
    KeypadView(decimalSeparator: ".", deleteLabel: "Delete") { _ in }
        .padding()
        .background(AppColors.Background.sheet)
}
#endif
#endif
