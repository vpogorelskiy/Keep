#if !os(Android)
import SwiftUI

/// A short message shown above the tab bar or home indicator, with an optional action (Undo).
public struct Toast: Identifiable, Equatable {
    public let id = UUID()
    public let message: String
    let systemImage: String?
    public let actionTitle: String?
    let actionAccessibilityIdentifier: String?
    public let action: (() -> Void)?
    let duration: TimeInterval

    public init(
        message: String,
        systemImage: String? = nil,
        actionTitle: String? = nil,
        actionAccessibilityIdentifier: String? = nil,
        duration: TimeInterval = 4,
        action: (() -> Void)? = nil
    ) {
        self.message = message
        self.systemImage = systemImage
        self.actionTitle = actionTitle
        self.actionAccessibilityIdentifier = actionAccessibilityIdentifier
        self.duration = duration
        self.action = action
    }

    public static func == (lhs: Toast, rhs: Toast) -> Bool {
        lhs.id == rhs.id
    }
}

/// The capsule that displays a `Toast`.
public struct ToastView: View {
    private let toast: Toast
    private let onAction: () -> Void

    public init(_ toast: Toast, onAction: @escaping () -> Void) {
        self.toast = toast
        self.onAction = onAction
    }

    public var body: some View {
        HStack(spacing: Spacing.sm) {
            if let systemImage = toast.systemImage {
                Image(systemName: systemImage)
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
        .background(AppColors.Background.surfaceRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(AppColors.separator, lineWidth: Constants.borderWidth))
        .shadow(color: .black.opacity(Constants.shadowOpacity), radius: Constants.shadowRadius, y: Constants.shadowOffsetY)
    }

    private enum Constants {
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
                    AccessibilityNotification.Announcement(current.message).post()
                    try? await Task.sleep(for: .seconds(current.duration))
                    guard !Task.isCancelled, toast?.id == current.id else { return }
                    withAnimation { toast = nil }
                }
            }
        }
        .animation(.snappy, value: toast)
    }
}

#if !os(Android)
#Preview {
    ToastView(Toast(message: "“Housing” deleted", systemImage: "trash", actionTitle: "Undo")) {}
        .padding()
        .background(AppColors.Background.grouped)
}
#endif
#endif
