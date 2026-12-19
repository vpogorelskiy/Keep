import Foundation

/// Turns microphone loudness into a 0...1 level for the waveform. Phones and rooms differ a lot, so
/// the scale adapts: it follows the background noise and the loudest recent speech, and speech
/// always uses most of it while steady noise stays flat.
struct VoiceLevelMeter {
    // MARK: - Public Methods

    mutating func level(forRMS rms: Float) -> Float {
        let target = rms > 0 ? scaled(decibels: max(20 * log10(rms), Constants.lowestDb)) : 0
        let smoothing = target > current ? Constants.rise : Constants.fall
        current += (target - current) * smoothing
        return current
    }

    /// Splits audio into even windows, at least one, and returns the loudness of each.
    static func windowRMS(
        _ samples: UnsafeBufferPointer<Float>,
        windowFrames: Int
    ) -> [Float] {
        guard !samples.isEmpty, windowFrames > 0 else { return [] }
        let windowCount = max(1, samples.count / windowFrames)
        let frames = samples.count / windowCount
        return (0..<windowCount).map { window in
            let start = window * frames
            let sum = samples[start..<(start + frames)].reduce(Float(0)) { $0 + $1 * $1 }
            return (sum / Float(frames)).squareRoot()
        }
    }

    // MARK: - Private Variables

    private var current: Float = 0
    private var noiseDb: Float?
    private var peakDb: Float = Constants.lowestDb

    // MARK: - Constants

    private enum Constants {
        static let lowestDb: Float = -70
        /// How far above the noise a sound must be to show at all.
        static let gateDb: Float = 3
        /// The narrowest scale, so that faint noise is never blown up to full height.
        static let minimumSpanDb: Float = 15
        /// Per level update: the noise estimate creeps up, the peak slowly lets go.
        static let noiseRiseDb: Float = 0.05
        static let peakFallDb: Float = 0.2
        /// Below 1, which lifts quieter sounds.
        static let curve: Float = 0.6
        static let rise: Float = 0.9
        static let fall: Float = 0.5
    }
}

// MARK: - Private Methods

private extension VoiceLevelMeter {
    mutating func scaled(decibels: Float) -> Float {
        let noise = min(decibels, (noiseDb ?? decibels) + Constants.noiseRiseDb)
        noiseDb = noise
        peakDb = max(decibels, peakDb - Constants.peakFallDb)
        let span = max(peakDb - noise, Constants.minimumSpanDb)
        let position = (decibels - noise - Constants.gateDb) / span
        return pow(min(1, max(0, position)), Constants.curve)
    }
}
