import Assets
import SwiftUI

/// A short message shown above the tab bar or home indicator, with an optional action (Undo).
public struct Toast: Identifiable, Equatable {
    public let id = UUID()
    public let message: String
    let icon: String?
    public let actionTitle: String?
    let actionAccessibilityIdentifier: String?
    public let action: (() -> Void)?
    let duration: TimeInterval

    public init(
        message: String,
        icon: String? = nil,
        actionTitle: String? = nil,
        actionAccessibilityIdentifier: String? = nil,
        duration: TimeInterval = 4,
        action: (() -> Void)? = nil
    ) {
        self.message = message
        self.icon = icon
        self.actionTitle = actionTitle
        self.actionAccessibilityIdentifier = actionAccessibilityIdentifier
        self.duration = duration
        self.action = action
    }

    public static func == (lhs: Toast, rhs: Toast) -> Bool {
        lhs.id == rhs.id
    }
}

/// Displays a `Toast`: a capsule, on Android a snackbar.
public struct ToastView: View {
    private let toast: Toast
    private let onAction: () -> Void

    public init(_ toast: Toast, onAction: @escaping () -> Void) {
        self.toast = toast
        self.onAction = onAction
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            if let icon = toast.icon {
                Image(icon: icon)
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityHidden(true)
            }
            Text(toast.message)
                .font(AppFonts.body)
                .foregroundStyle(AppColors.Text.primary)
                .lineLimit(2)
            Spacer(minLength: Spacing.xs)
            if let actionTitle = toast.actionTitle {
                Button(actionTitle, action: onAction)
                    .font(AppFonts.headline)
                    .foregroundStyle(AppColors.accent)
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(toast.actionAccessibilityIdentifier ?? "")
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: Constants.height)
        .background(AppColors.Background.surfaceRaised, in: Constants.shape)
        .overlay(Constants.shape.strokeInside(AppColors.separator, lineWidth: Constants.borderWidth))
        .shadow(color: .black.opacity(Constants.shadowOpacity), radius: Constants.shadowRadius, y: Constants.shadowOffsetY)
        .snackbarColors()
    }

    private enum Constants {
        /// Material's snackbar has almost square corners.
        #if os(Android)
        static let shape = RoundedRectangle(cornerRadius: 4)
        #else
        static let shape = Capsule()
        #endif
        static let height: CGFloat = 52
        static let borderWidth: CGFloat = 1
        static let shadowOpacity: Double = 0.1
        static let shadowRadius: CGFloat = 8
        static let shadowOffsetY: CGFloat = 4
    }
}

public extension View {
    /// Shows `toast` at the bottom, announces it to VoiceOver and clears it after its duration.
    func toast(_ toast: Binding<Toast?>) -> some View {
        modifier(ToastModifier(toast: toast))
    }
}

struct ToastModifier: ViewModifier {
    @Binding var toast: Toast?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let current = toast {
                ToastView(current) {
                    current.action?()
                    toast = nil
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.md)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: current.id) {
                    AccessibilityAnnouncement.post(current.message)
                    try? await Task.sleep(for: .seconds(current.duration))
                    guard !Task.isCancelled, toast?.id == current.id else { return }
                    withAnimation { toast = nil }
                }
            }
        }
        .animation(.snappy, value: toast)
    }
}
