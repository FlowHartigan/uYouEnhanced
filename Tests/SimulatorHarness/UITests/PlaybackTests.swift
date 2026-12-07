import XCTest

final class PlaybackTests: XCTestCase {
    private func launch(_ fixture: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["fixture=\(fixture)"]
        app.launch()
        XCTAssertTrue(app.buttons["open-all"].waitForExistence(timeout: 10))
        app.buttons["open-all"].tap()
        XCTAssertTrue(app.buttons["download-entry"].waitForExistence(timeout: 10))
        app.buttons["download-entry"].tap()
        return app
    }

    func testRepairedLegacyItemActuallyPlaysAndExports() {
        let app = launch("legacy")
        assertStatus("Playback advancing", in: app, timeout: 15)
        app.buttons["export-file"].tap()
        assertStatus("Export verified", in: app, timeout: 10)
        XCTAssertTrue(app.buttons["share-export"].exists)
    }

    func testCurrentVideoItemPlays() {
        let app = launch("current")
        assertStatus("Playback advancing", in: app, timeout: 15)
    }

    func testMissingArtworkDoesNotPreventPlaybackOrExport() {
        let app = launch("no-artwork")
        assertStatus("Playback advancing", in: app, timeout: 15)
        app.buttons["export-file"].tap()
        assertStatus("Export verified", in: app, timeout: 10)
    }

    func testExistingArtworkStillAllowsPlayback() {
        let app = launch("has-artwork")
        assertStatus("Playback advancing", in: app, timeout: 15)
    }

    func testUnrepairedLegacyMetadataCannotOpen() {
        assertRejected("legacy-unrepaired")
    }

    func testMissingVideoFailsWithoutClosingApp() {
        assertRejected("missing")
    }

    func testCorruptVideoFailsWithoutClosingApp() {
        assertRejected("corrupt")
    }

    private func assertStatus(_ expected: String, in app: XCUIApplication, timeout: TimeInterval) {
        let status = app.staticTexts["test-status"]
        let matching = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: status)
        XCTAssertEqual(XCTWaiter.wait(for: [matching], timeout: timeout), .completed, "Expected status: \(expected)")
    }

    private func assertRejected(_ fixture: String) {
        let app = launch(fixture)
        assertStatus("Cannot play file", in: app, timeout: 10)
        XCTAssertEqual(app.state, .runningForeground)
        XCTAssertFalse(app.buttons["export-file"].exists)
    }
}
