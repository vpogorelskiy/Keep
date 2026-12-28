import TestSupport
import XCTest
@testable import CoreUI

/// A gear button tap reaches whoever reads the requests at that moment, once.
@MainActor
final class SettingsNavigationHandlerTests: XCTestCase {
    func testARequestIsReadOnce_AndNotKeptForALaterReader() async {
        let sut = SettingsNavigationHandler()
        let root = StreamRecorder(sut.openSettingsRequests())

        sut.openSettings()
        await waitUntil { root.values.count == 1 }
        let later = StreamRecorder(sut.openSettingsRequests())
        // Nothing to wait for: give a replayed request the chance to arrive.
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(root.values.count, 1)
        XCTAssertTrue(later.values.isEmpty)
        root.stop()
        later.stop()
    }
}
