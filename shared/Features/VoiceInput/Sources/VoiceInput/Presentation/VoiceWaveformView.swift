import CoreUI
import SwiftUI

/// The only level indicator while recording: bars scrolling along the card's bottom edge.
///
/// With Reduce Motion, and on Android, whose SkipUI has no `Canvas`, a single bar shows the current level instead.
struct VoiceWaveformView: View {
    // MARK: - Constructors

    init(levels: [Float]) {
        self.levels = levels
    }

    // MARK: - UI Structure

    var body: some View {
        indicator
        .frame(height: Constants.height)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var indicator: some View {
        #if os(Android)
        staticLevel
        #else
        if reduceMotion {
            staticLevel
        } else {
            bars
        }
        #endif
    }

    #if !os(Android)
    private var bars: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(max(levels.count, 1))
            for (index, level) in levels.enumerated() {
                let height = Constants.minimumBarHeight
                    + CGFloat(level) * (size.height - Constants.minimumBarHeight)
                let bar = CGRect(
                    x: CGFloat(index) * step,
                    y: (size.height - height) / 2,
                    width: Constants.barWidth,
                    height: height
                )
                context.fill(
                    Path(roundedRect: bar, cornerRadius: Constants.barWidth / 2),
                    with: .color(AppColors.accent)
                )
            }
        }
    }
    #endif

    private var staticLevel: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AppColors.Control.track)
                Capsule()
                    .fill(AppColors.accent)
                    .frame(width: proxy.size.width * CGFloat(levels.last ?? 0))
            }
            .frame(height: Constants.staticBarHeight)
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: - Private Variables

    private let levels: [Float]

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Constants

    private enum Constants {
        static let height: CGFloat = 21
        static let barWidth: CGFloat = 3
        static let minimumBarHeight: CGFloat = 4
        static let staticBarHeight: CGFloat = 4
    }
}

/// Indeterminate progress in the waveform's place, while the transcript is being understood.
struct VoiceProgressLine: View {
    // MARK: - UI Structure

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AppColors.Control.track)
                Capsule()
                    .fill(AppColors.accent)
                    .frame(width: proxy.size.width * Constants.segmentShare)
                    .offset(x: segmentOffset(width: proxy.size.width))
            }
        }
        .frame(height: Constants.height)
        .frame(height: Constants.rowHeight)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: Constants.duration).repeatForever(autoreverses: true)) {
                isAtEnd = true
            }
        }
    }

    // MARK: - Private Variables

    @State private var isAtEnd = false

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Constants

    private enum Constants {
        static let height: CGFloat = 4
        static let rowHeight: CGFloat = 21
        static let segmentShare: CGFloat = 0.35
        static let centeredPosition: CGFloat = 0.5
        static let duration: TimeInterval = 0.9
    }
}

// MARK: - Private Methods

private extension VoiceProgressLine {
    func segmentOffset(width: CGFloat) -> CGFloat {
        let travel = width * (1 - Constants.segmentShare)
        if reduceMotion { return travel * Constants.centeredPosition }
        return isAtEnd ? travel : 0
    }
}
