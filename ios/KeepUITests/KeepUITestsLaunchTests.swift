//
//  KeepUITestsLaunchTests.swift
//  KeepUITests
//

import CoreUI
import XCTest

final class KeepUITestsLaunchTests: BaseUITest {
    func testLaunchScreenshot() throws {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Launch Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
