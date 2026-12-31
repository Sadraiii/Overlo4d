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

    func testPictures() throws {
        launch("share")
        sleep(8)

        for page in ["training", "food", "sleep", "timers", "water-buttons", "training-buttons"] {
            launch(page)
            let allow = springboard.buttons["Allow"]
            if allow.waitForExistence(timeout: 5) { allow.tap() }
            sleep(1)
            XCUIDevice.shared.press(.home)
            sleep(12)
            openNotifications()
            if page.hasSuffix("buttons") {
                try shot("\(page)-before")
                let title = page == "water-buttons" ? "Time for water" : "Time to train"
                let banner = springboard.descendants(matching: .any)
                    .matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
                if banner.waitForExistence(timeout: 5) {
                    banner.press(forDuration: 1.5)
                    sleep(3)
                }
                try shot(page)
            } else {
                try shot(page)
            }
            XCUIDevice.shared.press(.home)
            sleep(2)
        }
    }
}
