import Analytics
import Assets
import CoreUI
import CoreUtilities
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import VoiceInputApi

/// The voice sheet: every state fits the same regions, so the height and the buttons never move.
struct VoiceCaptureSheet: View {
    // MARK: - Constructors

    init(viewModel: VoiceCaptureViewModel) {
        self.viewModel = viewModel
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: 0) {
            mainContent
                .frame(height: mainHeight, alignment: .topLeading)
                .padding(.bottom, Constants.mainBottomSpacing)
            indicator
                .frame(height: Constants.indicatorHeight)
                .padding(.bottom, Constants.indicatorBottomSpacing)
            buttons
        }
        .padding(.top, Constants.topPadding)
        .padding(.horizontal, Spacing.md)
        .padding(.bottom, Spacing.sm)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height + bottomExtra(safeAreaBottom: proxy.safeAreaInsets.bottom)
        } action: { height in
            contentHeight = height
        }
        .keepsHeightInSheet()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .sheetBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.VoiceInput.sheet)
        .presentationDetents([.height(max(contentHeight, Constants.minimumHeight))])
        .presentationDragIndicator(.visible)
        .sheetCornerRadius(CornerRadius.sheet)
        .trackScreen(.voiceInput)
        .task {
            viewModel.start()
        }
        .onDisappear {
            viewModel.sheetDisappeared()
        }
        .onChange(of: viewModel.action) { _, action in
            guard let action else { return }
            actionHandler.handle(action)
            viewModel.consumeAction()
        }
        .onChange(of: viewModel.phase) { oldPhase, newPhase in
            announce(oldPhase: oldPhase, newPhase: newPhase)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                viewModel.appLeftForeground()
            }
        }
        #if os(Android)
        // App lock holds back `onChange` until the unlock, and the microphone can't wait for that. A task that is
        // already running goes on (ADR 0090).
        .task {
            await viewModel.follow(leavingTheApp: NotificationCenter.default.events(named: .appDidEnterBackground))
        }
        #endif
    }

    @ViewBuilder private var mainContent: some View {
        switch viewModel.phase {
        case .noSpeech:
            messageContent(
                title: Strings.VoiceInput.didntCatchTitle,
                message: Strings.VoiceInput.didntCatchMessage,
                identifier: UITestIdentifiers.VoiceInput.noSpeechCard
            )
        case .unavailable(let reason):
            messageContent(
                title: unavailableTitle(reason),
                message: unavailableMessage(reason),
                identifier: UITestIdentifiers.VoiceInput.unavailableCard
            )
        default:
            VStack(alignment: .leading, spacing: Constants.statusBottomSpacing) {
                statusRow
                transcriptView
            }
        }
    }

    private var statusRow: some View {
        HStack(spacing: Spacing.xs) {
            statusIcon
            Text(statusText)
                .font(AppFonts.footnoteEmphasized.tabularDigits)
                .foregroundStyle(AppColors.Text.secondary)
                .accessibilityIdentifier(isUnderstanding ? UITestIdentifiers.VoiceInput.understanding : "")
        }
        .frame(height: Constants.statusHeight)
    }

    @ViewBuilder private var statusIcon: some View {
        if isUnderstanding {
            ProgressView()
                .miniControlSize()
        } else {
            Circle()
                .fill(AppColors.Money.negative)
                .frame(width: Constants.dotSize, height: Constants.dotSize)
                .padding(.leading, Constants.dotLeading)
        }
    }

    private var transcriptView: some View {
        NewestLinesView(height: transcriptHeight) {
            Text(viewModel.transcript)
                .font(Constants.transcriptFont)
                .foregroundStyle(isUnderstanding ? AppColors.Text.secondary : AppColors.Text.primary)
                .frame(maxWidth: .infinity, minHeight: transcriptHeight, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(UITestIdentifiers.VoiceInput.transcript)
        }
    }

    @ViewBuilder private var indicator: some View {
        switch viewModel.phase {
        case .idle, .recording, .stopping:
            VoiceWaveformView(levels: viewModel.levels)
        case .understanding:
            VoiceProgressLine()
        case .noSpeech, .unavailable:
            Color.clear
        }
    }

    private var buttons: some View {
        HStack(spacing: Spacing.sm) {
            PrimaryActionButton(Strings.Common.cancel, role: .neutral, action: viewModel.cancel)
                .accessibilityIdentifier(UITestIdentifiers.VoiceInput.cancelButton)
            primaryButton
        }
    }

    @ViewBuilder private var primaryButton: some View {
        switch viewModel.phase {
        case .noSpeech, .unavailable(.recognizerUnavailable), .unavailable(.audio):
            PrimaryActionButton(Strings.Common.tryAgain, action: viewModel.retry)
                .accessibilityIdentifier(UITestIdentifiers.VoiceInput.tryAgainButton)
        case .unavailable(.permissionDenied):
            PrimaryActionButton(Strings.VoiceInput.openSettings, action: openAppSettings)
                .accessibilityIdentifier(UITestIdentifiers.VoiceInput.openSettingsButton)
        default:
            PrimaryActionButton(Strings.Common.done, isEnabled: viewModel.phase == .recording, action: viewModel.done)
                .accessibilityIdentifier(UITestIdentifiers.VoiceInput.doneButton)
        }
    }

    // MARK: - Private Variables

    @State private var contentHeight: CGFloat = 0
    @ScaledMetric(relativeTo: .title3)
    private var transcriptHeight = Constants.transcriptHeight

    private let viewModel: VoiceCaptureViewModel

    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.scenePhase)
    private var scenePhase

    private var isUnderstanding: Bool {
        viewModel.phase == .understanding
    }

    private var mainHeight: CGFloat {
        Constants.statusHeight + Constants.statusBottomSpacing + transcriptHeight
    }

    // MARK: - Constants

    private enum Constants {
        static let topPadding: CGFloat = 24
        static let statusHeight: CGFloat = 20
        static let statusBottomSpacing: CGFloat = 10
        static let transcriptHeight: CGFloat = 96
        static let transcriptFont = Font.title3
        static let mainBottomSpacing: CGFloat = 19
        static let indicatorHeight: CGFloat = 21
        static let indicatorBottomSpacing: CGFloat = 24
        static let dotSize: CGFloat = 8
        static let dotLeading: CGFloat = 2
        static let iconCircle: CGFloat = 40
        static let iconFont = Font.body.weight(.semibold)
        static let minimumHeight: CGFloat = 282
        static let floatingSheetExtra: CGFloat = 8
    }
}

// MARK: - Private Methods

private extension VoiceCaptureSheet {
    /// Space under the buttons. From iOS 26 a short sheet floats above the screen edge and the system
    /// already leaves room under it; before that the sheet reaches the home indicator.
    func bottomExtra(safeAreaBottom: CGFloat) -> CGFloat {
        if #available(iOS 26.0, *) {
            return Constants.floatingSheetExtra
        }
        return safeAreaBottom
    }

    var statusText: String {
        guard !isUnderstanding else { return Strings.VoiceInput.understanding }
        let elapsed = Duration.seconds(viewModel.elapsedSeconds).formatted(.time(pattern: .minuteSecond).locale(.app))
        return Strings.VoiceInput.listening(elapsed: elapsed)
    }

    func messageContent(
        title: String,
        message: String,
        identifier: String
    ) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(icon: Icons.VoiceInput.microphone)
                .font(Constants.iconFont)
                .foregroundStyle(AppColors.Text.secondary)
                .frame(width: Constants.iconCircle, height: Constants.iconCircle)
                .background(AppColors.Background.surfaceRaised, in: Circle())
                .accessibilityHidden(true)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.Text.primary)
                    Text(message)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    func unavailableTitle(_ reason: VoiceCaptureUnavailableReason) -> String {
        switch reason {
        case .permissionDenied: Strings.VoiceInput.permissionTitle
        case .recognizerUnavailable: Strings.VoiceInput.recognizerUnavailableTitle
        case .audio: Strings.VoiceInput.audioUnavailableTitle
        }
    }

    func unavailableMessage(_ reason: VoiceCaptureUnavailableReason) -> String {
        switch reason {
        case .permissionDenied:
            #if os(Android)
            Strings.VoiceInput.microphonePermissionMessage
            #else
            Strings.VoiceInput.permissionMessage
            #endif
        case .recognizerUnavailable: Strings.VoiceInput.recognizerUnavailableMessage
        case .audio: Strings.VoiceInput.audioUnavailableMessage
        }
    }

    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        Task {
            // Not the environment's `openURL`: on Android it can't open the settings and crashes.
            if await !UIApplication.shared.open(url) {
                Logger.shared.error("[VoiceCaptureSheet] Can't open the app's settings")
            }
            viewModel.cancel()
        }
    }

    func announce(
        oldPhase: VoiceCaptureViewModel.Phase,
        newPhase: VoiceCaptureViewModel.Phase
    ) {
        switch newPhase {
        case .recording where oldPhase == .idle:
            AccessibilityAnnouncement.post(Strings.VoiceInput.listeningAnnouncement)
        case .understanding:
            AccessibilityAnnouncement.post(Strings.VoiceInput.understanding)
        default:
            break
        }
    }
}
