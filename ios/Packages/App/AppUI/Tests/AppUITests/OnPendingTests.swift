import Observation
import SwiftUI
import TestSupport
import UIKit
import XCTest
@testable import AppUI

/// How `MainTabView` takes a tapped notification or an up-to-date file that may be older than the view.
@MainActor
final class OnPendingTests: XCTestCase {
    private var window: UIWindow!

    override func setUp() async throws {
        try await super.setUp()
        window = UIWindow(frame: UIScreen.main.bounds)
    }

    override func tearDown() async throws {
        window.isHidden = true
        window = nil
        try await super.tearDown()
    }

    func testValueSetBeforeTheViewExists_IsTakenOnce() async {
        let source = PendingSource(value: "launch")

        show(source)

        await waitUntil { source.taken == ["launch"] && source.value == nil }
    }

    func testValueSetLater_IsTaken_AndTheSameOneAgain() async {
        let source = PendingSource(value: nil)
        show(source)

        source.value = "tap"
        await waitUntil { source.taken == ["tap"] && source.value == nil }
        // Let the view see that the value was cleared.
        try? await Task.sleep(for: .milliseconds(50))
        source.value = "tap"

        await waitUntil { source.taken == ["tap", "tap"] }
    }
}

// MARK: - Private Methods

private extension OnPendingTests {
    func show(_ source: PendingSource) {
        window.rootViewController = UIHostingController(rootView: PendingProbe(source: source))
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
    }
}

// MARK: - Doubles

@MainActor
@Observable
private final class PendingSource {
    var value: String?
    @ObservationIgnored private(set) var taken: [String] = []

    init(value: String?) {
        self.value = value
    }

    func take(_ value: String) {
        taken.append(value)
        self.value = nil
    }
}

private struct PendingProbe: View {
    let source: PendingSource

    var body: some View {
        Text("probe").onPending(source.value) { source.take($0) }
    }
}
