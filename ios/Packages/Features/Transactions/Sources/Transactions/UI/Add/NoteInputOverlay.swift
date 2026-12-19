import Assets
import CoreUI
import SwiftUI

struct NoteInputOverlay: View {
    // MARK: - Public Variables

    private let onCommit: (String) -> Void
    private let onClose: () -> Void

    // MARK: - Private Variables

    @State private var draft: String
    @State private var keyboardHeight: CGFloat = 0
    @FocusState private var isFocused: Bool

    // MARK: - Constructors

    init(initialNotes: String, onCommit: @escaping (String) -> Void, onClose: @escaping () -> Void) {
        self.onCommit = onCommit
        self.onClose = onClose
        self._draft = State(initialValue: initialNotes)
    }

    // MARK: - Public Methods

    var body: some View {
        TextField(Strings.Transactions.formNotesPlaceholder, text: $draft, axis: .vertical)
            .lineLimit(1...)
            .focused($isFocused)
            .onAppear { isFocused = true }
            .submitLabel(.done)
            .onChange(of: draft) { newValue in
                if newValue.hasSuffix("\n") {
                    let finalized = String(newValue.dropLast())
                    draft = finalized
                    DispatchQueue.main.async {
                        onCommit(finalized)
                        onClose()
                    }
                }
            }
            .font(AppFonts.body)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(AppColors.Background.surfaceRaised, in: RoundedRectangle(cornerRadius: CornerRadius.control))
            .accessibilityIdentifier(UITestIdentifiers.Transactions.notesField)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, keyboardHeight + Spacing.md)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
                guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                keyboardHeight = frame.height
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardHeight = 0
            }
            .shadowOverlay(onClose: onClose)
    }
}
