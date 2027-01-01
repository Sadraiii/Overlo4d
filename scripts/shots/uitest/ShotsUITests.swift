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

    /// Pressing the banner as it arrives opens it with its buttons.
    func testPictures() throws {
        for (index, title, name) in [(8, "Time for water", "buttons-water"), (0, "Time to train", "buttons-training"), (0, "Time to train", "banner-training")] {
            launch("\(index)")
            let allow = springboard.buttons["Allow"]
            if allow.waitForExistence(timeout: 3) { allow.tap() }
            XCUIDevice.shared.press(.home)
            let banner = card.exists ? card : springboard.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@ OR label CONTAINS %@", "NotificationShortLookView", title)).firstMatch
            if banner.waitForExistence(timeout: 20) {
                if name.hasPrefix("buttons") {
                    banner.press(forDuration: 1.5)
                    sleep(3)
                }
            }
            try shot(name)
            try log(name, springboard.debugDescription)
            XCUIDevice.shared.press(.home)
            sleep(8)
        }
    }
}
