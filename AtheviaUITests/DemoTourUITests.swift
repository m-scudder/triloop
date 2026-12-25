import XCTest

/// Walks through "miss a run, next week adjusts" for the portfolio recording.
/// It prints each tap with its time and place, so the clip can show where the finger was.
/// Runs only when a recording asks for it.
final class DemoTourUITests: XCTestCase {

    @MainActor
    func testMissARun() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DEMO_TOUR"] == "1", "Only for recordings")
        let app = XCUIApplication()
        app.launchArguments = [
            "--demo-recording-ui-tests", "--disable-analytics",
            "-automaticallyImportWorkouts", "NO",
            "-automaticallyScheduleWorkouts", "NO",
            "-notificationPromptDismissed", "YES"
        ]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 60))
        let size = app.windows.firstMatch.frame.size
        log("SIZE", size.width, size.height)
        pause(2.5); log("HOME")

        tap(app.tabBars.buttons["Plan"])
        let options = app.buttons["Workout options"]
        XCTAssertTrue(options.waitForExistence(timeout: 20))
        pause(1.5); log("PLAN")
        tap(options)
        let skip = app.buttons["Skip Workout"].firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 10))
        pause(1); tap(skip)
        let title = app.staticTexts["Skip this workout?"]
        _ = title.waitForExistence(timeout: 10)
        pause(1); tap(app.buttons["Skip Workout"].firstMatch)
        XCTAssertTrue(app.staticTexts["Skipped"].waitForExistence(timeout: 10))
        pause(2); log("SKIPPED")

        tap(app.tabBars.buttons["Home"])
        let profile = app.buttons["Training profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 10))
        pause(1); tap(profile)
        let week = app.buttons["history.week.4"]
        reveal(week, in: app)
        pause(0.8); tap(week)
        XCTAssertTrue(app.navigationBars["Week 4 Analysis"].waitForExistence(timeout: 10))
        pause(2.5); log("ANALYSIS")
        let next = app.buttons["Preview Week 5"]
        reveal(next, in: app)
        pause(1.5); tap(next)
        XCTAssertTrue(app.navigationBars["Week 5 Preview"].waitForExistence(timeout: 10))
        pause(2.5); log("NEXT")
        let surface = app.scrollViews.firstMatch
        surface.swipeUp(velocity: .slow)
        pause(3); log("END")
    }

    private func pause(_ seconds: TimeInterval) { Thread.sleep(forTimeInterval: seconds) }

    private func log(_ what: String, _ x: Double = 0, _ y: Double = 0) {
        print("DEMO \(what) \(Date().timeIntervalSince1970) \(x) \(y)")
    }

    @MainActor
    private func tap(_ element: XCUIElement) {
        let f = element.frame
        log("TAP", f.midX, f.midY)
        element.tap()
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !element.isHittable {
            log("SWIPE")
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }
}
