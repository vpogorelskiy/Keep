#if canImport(SkipFuse)
import SkipFuse
#endif
import Assets
import CoreUI
import SwiftUI

/// The + in the middle of the tab bar: a tap adds a transaction, holding it starts voice input.
struct AddButton: View {
    // MARK: - Public Variables

    let onTap: () -> Void
    let onHold: () -> Void

    // MARK: - UI Structure

    var body: some View {
        Image(icon: Icons.AppUI.Tab.add, weight: .bold)
            .font(.title2)
            .foregroundStyle(AppColors.onAccent)
            .frame(width: Constants.size, height: Constants.size)
            .background(AppColors.accent, in: Circle())
            .tapAndHold(
                label: Strings.Common.add,
                holdLabel: ShellStrings.voiceTransaction,
                identifier: UITestIdentifiers.TabBar.add,
                onTap: onTap,
                onHold: onHold
            )
    }

    // MARK: - Constants

    private enum Constants {
        static var size: CGFloat { 48 }
    }
}

private extension View {
    /// One round button with two actions; TalkBack offers both, the second under `holdLabel`.
    func tapAndHold(
        label: String,
        holdLabel: String,
        identifier: String,
        onTap: @escaping () -> Void,
        onHold: @escaping () -> Void
    ) -> some View {
        #if os(Android)
        return composeModifier {
            TapAndHoldModifier(label: label, holdLabel: holdLabel, identifier: identifier, onTap: onTap, onHold: onHold)
        }
        #else
        return self
        #endif
    }
}

#if SKIP
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId

struct TapAndHoldModifier: ContentModifier {
    let label: String
    let holdLabel: String
    let identifier: String
    let onTap: () -> Void
    let onHold: () -> Void

    // The generated memberwise bridge passes the closures as non-escaping.
    init(
        label: String,
        holdLabel: String,
        identifier: String,
        onTap: @escaping () -> Void,
        onHold: @escaping () -> Void
    ) {
        self.label = label
        self.holdLabel = holdLabel
        self.identifier = identifier
        self.onTap = onTap
        self.onHold = onHold
    }

    // SKIP INSERT: @OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class, androidx.compose.ui.ExperimentalComposeUiApi::class)
    func modify(view: any View) -> any View {
        ComposeView { context in
            Box(modifier: context.modifier
                .clip(CircleShape)
                .combinedClickable(
                    role: Role.Button,
                    onLongClickLabel: holdLabel,
                    onLongClick: { onHold() },
                    onClick: { onTap() }
                )
                .semantics {
                    contentDescription = label
                    testTagsAsResourceId = true
                }
                .testTag(identifier)
            ) {
                // The glyph would add its own name.
                Box(modifier: Modifier.clearAndSetSemantics { }) {
                    view.Compose(context: context.content())
                }
            }
        }
    }
}
#endif
