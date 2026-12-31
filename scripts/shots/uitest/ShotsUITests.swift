import XCTest

/// Temporary: allows notifications, then photographs them as iOS shows them.
@MainActor
final class ShotsUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var folder: String { ProcessInfo.processInfo.environment["SHOTS_DIR"]! }

    private func launch(_ page: String) {
        let app = XCUIApplication()
        app.launchEnvironment = ["SHOT_PAGE": page, "SHOTS_DIR": folder]
        app.launch()
    }

    private func shot(_ name: String) throws {
        try XCUIScreen.main.screenshot().pngRepresentation
            .write(to: URL(fileURLWithPath: folder).appending(path: "\(name).png"))
    }

    private func openNotifications() {
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.001))
            .press(forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.95)))
        sleep(3)
    }

    private var card: XCUIElement {
        springboard.descendants(matching: .any).matching(identifier: "NotificationShortLookView").firstMatch
    }

    private func deliver(_ index: Int) {
        launch("\(index)")
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        sleep(1)
        XCUIDevice.shared.press(.home)
        // Long enough for the banner to leave, or it swallows the swipe.
        sleep(11)
        openNotifications()
    }

    private func log(_ name: String, _ text: String) throws {
        try text.write(to: URL(fileURLWithPath: folder).appending(path: "\(name).txt"), atomically: true, encoding: .utf8)
    }

    func testPictures() throws {
        launch("share")
        sleep(8)

        for index in 0..<17 {
            deliver(index)
            let name = String(format: "note-%02d", index)
            try shot(name)
            if card.exists {
                let frame = card.frame
                try log(name, "\(frame.minX) \(frame.minY) \(frame.width) \(frame.height)")
            } else if index == 0 {
                try log("hierarchy", springboard.debugDescription)
            }
            XCUIDevice.shared.press(.home)
            sleep(1)
        }

        // Water and "Time to train" again, pressed to show their buttons.
        for (index, title, name) in [(8, "Time for water", "buttons-water"), (0, "Time to train", "buttons-training")] {
            deliver(index)
            let target = card.exists ? card : springboard.staticTexts[title].firstMatch
            if target.waitForExistence(timeout: 5) {
                target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 2)
                sleep(3)
            }
            try shot(name)
            try log(name, springboard.debugDescription)
            XCUIDevice.shared.press(.home)
            sleep(2)
        }
    }
}
