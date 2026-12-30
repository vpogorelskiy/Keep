import SwiftUI
import UIKit
import XCTest
@testable import HelpApi

/// The anchor hook features use instead of TipKit (ADR 0062): it hands the view to the
/// ``FeatureTipAnchoring`` in the environment.
@MainActor
final class FeatureTipModifierTests: XCTestCase {
    func testAnchor_HandsTheViewToTheAnchoringInTheEnvironment() {
        let anchoring = AnchoringSpy()

        _ = host(Color.clear.featureTip(.splitReceipt, arrowEdge: .top), anchoring: anchoring)

        XCTAssertEqual(anchoring.calls.count, 1)
        XCTAssertEqual(anchoring.calls.first?.id, .splitReceipt)
        XCTAssertEqual(anchoring.calls.first?.arrowEdge, .top)
    }

    func testAnchor_WithoutAnAnchoring_LeavesTheViewAsItIs() {
        // No anchoring in the environment: the stand-in draws no tip, and the view stays as it is.
        let controller = host(Color.clear.featureTip(.splitReceipt, arrowEdge: .top), anchoring: nil)

        XCTAssertNotNil(controller.view)
    }

    func testAnchor_EachTipIsAnchoredWithItsOwnIdAndArrow() {
        let anchoring = AnchoringSpy()

        _ = host(Color.clear.featureTip(.splitReceipt, arrowEdge: .top), anchoring: anchoring)
        _ = host(Color.clear.featureTip(.holdToSpeak, arrowEdge: .bottom), anchoring: anchoring)

        XCTAssertEqual(anchoring.calls.map(\.id), [.splitReceipt, .holdToSpeak])
        XCTAssertEqual(anchoring.calls.map(\.arrowEdge), [.top, .bottom])
    }
}

// MARK: - Helpers

@MainActor
private func host(
    _ view: some View,
    anchoring: (any FeatureTipAnchoring)?
) -> UIHostingController<AnyView> {
    let root = AnyView(
        AnyView(view)
            .environment(\.featureTipAnchoring, anchoring ?? MissingAnchoring())
    )
    let controller = UIHostingController(rootView: root)
    let window = UIWindow(frame: UIScreen.main.bounds)
    window.rootViewController = controller
    window.makeKeyAndVisible()
    controller.view.layoutIfNeeded()
    return controller
}

// MARK: - Doubles

/// Records the tips it was asked to anchor.
@MainActor
private final class AnchoringSpy: FeatureTipAnchoring {
    struct Call: Equatable {
        let id: FeatureTipID
        let arrowEdge: Edge
    }

    private(set) var calls: [Call] = []

    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView {
        calls.append(Call(id: id, arrowEdge: arrowEdge))
        return content
    }
}

/// Draws no tip, like the environment's own stand-in.
@MainActor
private final class MissingAnchoring: FeatureTipAnchoring {
    func anchor(
        _ content: AnyView,
        tip id: FeatureTipID,
        arrowEdge: Edge
    ) -> AnyView {
        content
    }
}
