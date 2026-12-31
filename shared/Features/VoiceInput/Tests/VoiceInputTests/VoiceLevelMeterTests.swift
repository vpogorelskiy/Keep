import VoiceInputApi
import XCTest

final class VoiceLevelMeterTests: XCTestCase {
    func testDigitalSilence_isZero() {
        var meter = VoiceLevelMeter()

        XCTAssertEqual(meter.level(forRMS: 0), 0)
    }

    func testDigitalSilence_doesNotWidenTheScale() {
        var meter = VoiceLevelMeter()
        for _ in 0..<5 {
            _ = meter.level(forRMS: 0)
        }
        settle(&meter, decibels: -60)

        XCTAssertGreaterThan(settled(&meter, decibels: -45), 0.6)
    }

    func testSteadyRoomNoise_staysFlat() {
        var meter = VoiceLevelMeter()
        var level: Float = 1
        for index in 0..<200 {
            level = meter.level(forRMS: rms(decibels: index.isMultiple(of: 2) ? -58 : -56))
        }

        XCTAssertLessThan(level, 0.1)
    }

    func testQuietMicrophone_speechStillUsesTheScale() {
        var meter = VoiceLevelMeter()
        settle(&meter, decibels: -65)

        XCTAssertGreaterThan(settled(&meter, decibels: -50), 0.7)
    }

    func testLoudMicrophone_speechStillUsesTheScale() {
        var meter = VoiceLevelMeter()
        settle(&meter, decibels: -45)

        XCTAssertGreaterThan(settled(&meter, decibels: -20), 0.7)
    }

    func testSyllables_showAsDifferentHeights() {
        var meter = VoiceLevelMeter()
        settle(&meter, decibels: -60)
        let loud = settled(&meter, decibels: -32)

        var dip: Float = 1
        for _ in 0..<3 {
            dip = meter.level(forRMS: rms(decibels: -50))
        }

        XCTAssertGreaterThan(loud - dip, 0.2)
    }

    /// Android's recognizer reports loudness on a scale of its own, about -2 to 10 dB.
    func testDecibels_ofAnotherReference_useTheScaleTheSameWay() {
        var meter = VoiceLevelMeter()
        var level: Float = 1
        for _ in 0..<10 {
            level = meter.level(forDecibels: -2)
        }
        XCTAssertLessThan(level, 0.1)

        for _ in 0..<10 {
            level = meter.level(forDecibels: 10)
        }
        XCTAssertGreaterThan(level, 0.7)
    }

    func testNeverExceedsOne() {
        var meter = VoiceLevelMeter()
        settle(&meter, decibels: -60)

        XCTAssertLessThanOrEqual(settled(&meter, decibels: 0), 1)
    }

    func testRisesFasterThanItFalls() {
        var meter = VoiceLevelMeter()
        settle(&meter, decibels: -60)
        let firstRise = meter.level(forRMS: rms(decibels: -30))
        let top = settled(&meter, decibels: -30)
        let firstFall = top - meter.level(forRMS: rms(decibels: -60))

        XCTAssertGreaterThan(firstRise, firstFall)
        XCTAssertGreaterThan(firstFall, 0)
    }

    // MARK: - Windows

    func testWindows_longBufferGivesOneLevelPerWindow() {
        let halves = Array(repeating: Float(0.5), count: 2400) + Array(repeating: Float(0.1), count: 2400)

        let result = halves.withUnsafeBufferPointer { VoiceLevelMeter.windowRMS($0, windowFrames: 2400) }

        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result[0], 0.5, accuracy: 0.001)
        XCTAssertEqual(result[1], 0.1, accuracy: 0.001)
    }

    func testWindows_unevenLengthUsesWholeWindows() {
        let samples = Array(repeating: Float(0.5), count: 4410)

        let result = samples.withUnsafeBufferPointer { VoiceLevelMeter.windowRMS($0, windowFrames: 2400) }

        XCTAssertEqual(result.count, 1)
    }

    func testWindows_shortBufferStillGivesALevel() {
        let samples = Array(repeating: Float(0.5), count: 1024)

        let result = samples.withUnsafeBufferPointer { VoiceLevelMeter.windowRMS($0, windowFrames: 2400) }

        XCTAssertEqual(result.count, 1)
    }

    func testWindows_emptyBufferGivesNothing() {
        let result = [Float]().withUnsafeBufferPointer { VoiceLevelMeter.windowRMS($0, windowFrames: 2400) }

        XCTAssertTrue(result.isEmpty)
    }
}

// MARK: - Private Methods

private extension VoiceLevelMeterTests {
    func rms(decibels: Float) -> Float {
        Float(pow(10, Double(decibels) / 20))
    }

    func settle(
        _ meter: inout VoiceLevelMeter,
        decibels: Float
    ) {
        _ = settled(&meter, decibels: decibels)
    }

    func settled(
        _ meter: inout VoiceLevelMeter,
        decibels: Float
    ) -> Float {
        var level: Float = 0
        for _ in 0..<10 {
            level = meter.level(forRMS: rms(decibels: decibels))
        }
        return level
    }
}
