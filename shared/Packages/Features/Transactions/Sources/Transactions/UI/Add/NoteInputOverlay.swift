import Assets
import CoreUI
import CoreUtilities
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
            .lineLimit(nil)
            .focused($isFocused)
            .submitLabel(.done)
            // Done types a line break on iOS and submits on Android.
            .onSubmit { commit(draft) }
            .onChange(of: draft) { newValue in
                if newValue.hasSuffix("\n") {
                    let finalized = String(newValue.dropLast())
                    draft = finalized
                    DispatchQueue.main.async {
                        commit(finalized)
                    }
                }
            }
            .plainTextField()
            .font(AppFonts.body)
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .background(AppColors.Background.surfaceRaised, in: RoundedRectangle(cornerRadius: CornerRadius.control))
            .accessibilityIdentifier(UITestIdentifiers.Transactions.notesField)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, keyboardHeight + Spacing.md)
            .task { await focusAndFollowKeyboard() }
            .shadowOverlay(onClose: onClose)
    }
}

// MARK: - Private Methods

private extension NoteInputOverlay {
    func commit(_ notes: String) {
        onCommit(notes)
        onClose()
    }

    #if os(Android)
    /// The screen itself shrinks above the keyboard, so there is no height to follow.
    func focusAndFollowKeyboard() async {
        isFocused = true
    }
    #else
    /// Keeps the field above the keyboard until the calling task is cancelled.
    func focusAndFollowKeyboard() async {
        let heights = NotificationCenter.default.values(
            named: [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillHideNotification]
        ) { notification -> CGFloat? in
            guard notification.name == UIResponder.keyboardWillShowNotification else { return 0 }
            return (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect)?.height
        }
        // Focused only now, so the keyboard it brings up is already followed.
        isFocused = true
        for await height in heights {
            keyboardHeight = height
        }
    }
    #endif
}
