import Assets
import CoreUI
import HelpApi
import SwiftUI

/// Invisible tap + hold target for the middle ("add transaction") tab bar slot.
///
/// `.tabItem` content is rendered by UIKit as a `UITabBarItem` and never exists in the
/// SwiftUI view hierarchy, so it cannot carry gestures — a `LongPressGesture` or
/// `onTapGesture` attached inside `.tabItem` is silently dropped. This overlay sits
/// above the `TabView` as a `ZStack` sibling, aligned to the same five equal-width
/// columns the tab bar lays out, and captures touches for that middle column before they
/// reach the system tab bar button underneath.
///
/// - **Tap:** triggers `action` (opens Add Transaction) with a light haptic.
/// - **Hold (about 0.2s):** triggers `voiceAction` (voice input) with a firm haptic, played before the
///   microphone starts.
/// - **Tip:** the middle column anchors the "Hold + to speak" popover (`FeatureTipID.holdToSpeak`, ADR 0062), so it
///   points at the + icon of the tab bar underneath.
struct AddTabHitArea: View {
    // MARK: - Public Variables

    let action: () -> Void
    let voiceAction: () -> Void

    // MARK: - Constructors

    init(
        action: @escaping () -> Void,
        voiceAction: @escaping () -> Void
    ) {
        self.action = action
        self.voiceAction = voiceAction
    }

    // MARK: - UI Structure

    var body: some View {
        GeometryReader { proxy in
            // Five equal columns mirror the system tab bar's slots. Only the middle
            // column carries a content shape and gestures, so touches on the other four
            // slots pass through to the real tab bar buttons underneath.
            HStack(spacing: 0) {
                Color.clear.frame(maxWidth: .infinity)
                Color.clear.frame(maxWidth: .infinity)
                middleColumn
                    // A container (children stay reachable) so UI tests can tell whether the hit
                    // area is shown; the "+" button inside shares its identifier with the tab item.
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(UITestIdentifiers.TabBar.addHitArea)
                Color.clear.frame(maxWidth: .infinity)
                Color.clear.frame(maxWidth: .infinity)
            }
            .frame(height: Constants.barContentHeight + proxy.safeAreaInsets.bottom)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            // The height counts the home indicator inset, so the columns end at the screen's bottom edge
            // like the tab bar. Within the safe area they'd sit an inset higher: the column would cover
            // content above the bar and the tip's arrow would point above it. The reader
            // itself keeps the safe area, so `proxy.safeAreaInsets.bottom` still reads the inset.
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: holdCount)
    }

    private var middleColumn: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityIdentifier(UITestIdentifiers.TabBar.add)
            .accessibilityLabel(Strings.AppUI.addTransaction)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                action()
            }
            .accessibilityAction(named: Strings.AppUI.voiceInputQuickAction) {
                voiceAction()
            }
            .onTapGesture {
                tapCount += 1
                action()
            }
            .onLongPressGesture(
                minimumDuration: Constants.holdDuration,
                maximumDistance: Constants.holdMaximumDistance
            ) {
                holdCount += 1
                voiceAction()
            }
            .featureTip(.holdToSpeak, arrowEdge: .bottom)
    }

    // MARK: - Private Variables

    @State private var tapCount = 0
    @State private var holdCount = 0

    // MARK: - Constants

    private enum Constants {
        static let barContentHeight: CGFloat = 49
        static let holdDuration: TimeInterval = 0.2
        static let holdMaximumDistance: CGFloat = 30
    }
}
