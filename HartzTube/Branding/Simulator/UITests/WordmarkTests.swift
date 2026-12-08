import XCTest

final class WordmarkTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    private func assertHartzTube(_ app: XCUIApplication, phase: String = "", screenshot: String? = nil) {
        let logo = app.descendants(matching: .any)["fixture-logo"]
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "HartzTube"), object: logo)
        XCTAssertEqual(XCTWaiter.wait(for: [visible], timeout: 10), .completed, "Native title was not replaced\(phase)")
        XCTAssertEqual(app.descendants(matching: .any)["unrelated"].label, "Unrelated image")
        XCTAssertFalse(logo.frame.isEmpty)
        XCTAssertLessThan(logo.frame.minX, app.frame.minX + 60)
        XCTAssertLessThan(logo.frame.minY, app.frame.minY + 130)
        let inspect = app.buttons["inspect"]
        inspect.tap()
        XCTAssertEqual(inspect.value as? String, "red badge")
        if let screenshot {
            let capture = XCTAttachment(screenshot: logo.screenshot())
            capture.name = screenshot
            capture.lifetime = .keepAlways
            add(capture)
        }
    }

    func testColdRelaunchKeepsWordmark() {
        let app = XCUIApplication()
        app.launch()
        assertHartzTube(app)
        app.terminate()
        app.launch()
        assertHartzTube(app)
    }

    func testNativeReassignmentAndHeaderReconstruction() {
        let app = XCUIApplication()
        app.launch()
        assertHartzTube(app)
        app.buttons["reload-logo"].tap()
        assertHartzTube(app)
        app.buttons["recreate"].tap()
        assertHartzTube(app)
        XCUIDevice.shared.press(.home)
        app.activate()
        assertHartzTube(app)
    }

    func testAnonymousNativeTitleOnRelaunchAndRefresh() {
        let app = XCUIApplication()
        app.launchArguments = ["--first-then-anonymous", "--reset-launch-history"]
        app.launch()
        XCTAssertEqual(app.staticTexts["fixture-mode"].label, "Named title on first launch")
        assertHartzTube(app, phase: " on the first launch", screenshot: "HartzTube-launch-1")

        // Same installation and persisted launch history; do not reset on relaunch.
        app.launchArguments = ["--first-then-anonymous"]
        for opening in 2...6 {
            app.terminate()
            app.launch()
            XCTAssertEqual(app.staticTexts["fixture-mode"].label, "Anonymous title after relaunch")
            let phase = opening == 2 ? " after the second launch" : " on launch \(opening)"
            assertHartzTube(app, phase: phase, screenshot: "HartzTube-launch-\(opening)")
            if opening == 2 {
                app.buttons["reload-logo"].tap()
                assertHartzTube(app, phase: " after refreshing")
                app.buttons["recreate"].tap()
                assertHartzTube(app, phase: " after recreating the header")
            }
        }
        print("HartzTube visible across 6 cold launches on one installation")
    }

    func testExactNativeTextTitle() {
        let app = XCUIApplication()
        app.launchArguments = ["--text-title"]
        app.launch()
        let label = app.staticTexts["fixture-native-text"]
        XCTAssertTrue(label.waitForExistence(timeout: 5))
        XCTAssertEqual(label.label, "HartzTube")
    }
}
