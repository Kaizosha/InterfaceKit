import XCTest

/// The checks every Kaizōsha app starts with: the opening, Start, Preferences
/// and its pages, and the kit's turning rules. Add the app's own beside them.
final class LaunchTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launch()
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    func testOpeningShowsTheMarkAboveStart() {
        let mark = element("launch.kaizosha"), primary = element("start.primary")
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertTrue(element("start.secondary").isHittable)
        XCTAssertTrue(element("start.privacy").isHittable)
        if !isPad { XCTAssertLessThan(mark.frame.maxY, primary.frame.minY) }
    }

    func testPreferencesOpensItsPagesAndCloses() {
        XCTAssertTrue(element("start.secondary").waitForExistence(timeout: 10))
        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.close").waitForExistence(timeout: 5))
        XCTAssertFalse(element("start.primary").exists, "Start is hidden from VoiceOver while covered.")
        element("preferences.close").tap()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 5))
    }

    func testPrimaryActionOpensASheet() {
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        element("start.primary").tap()
        XCTAssertTrue(element("help.close").waitForExistence(timeout: 5))
        element("help.close").tap()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 5))
    }

    /// Every device turns: on its side Start stands beside the mark, and it is
    /// still there after Preferences opens and closes.
    func testTurningFollowsTheKit() {
        let mark = element("launch.kaizosha"), primary = element("start.primary")
        XCTAssertTrue(primary.waitForExistence(timeout: 10))
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        let beside = NSPredicate { _, _ in
            window.frame.width > window.frame.height
                && (mark.frame.maxX < primary.frame.minX || mark.frame.minX > primary.frame.maxX)
        }
        wait(for: [expectation(for: beside, evaluatedWith: nil)], timeout: 10)
        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.close").waitForExistence(timeout: 5))
        element("preferences.close").tap()
        wait(for: [expectation(for: beside, evaluatedWith: nil)], timeout: 10)
    }
}
