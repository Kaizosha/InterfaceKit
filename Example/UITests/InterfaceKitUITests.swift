import XCTest

/// Opens every component in the example the way a person would.
@MainActor
final class InterfaceKitUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launch()
    }

    func testOpeningShowsTheMarkAboveStart() {
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
        XCTAssertTrue(element("launch.kaizosha").exists)
        XCTAssertTrue(element("start.primary").exists)
        XCTAssertTrue(element("start.secondary").exists)
        XCTAssertTrue(element("start.studio").exists)
        XCTAssertTrue(element("start.terms").exists)
        XCTAssertTrue(element("start.privacy").exists)
        attachScreenshot("Start")
    }

    func testCatalogOpensEachSheet() {
        openCatalog()
        attachScreenshot("Catalog")

        element("catalog.credits").tap()
        XCTAssertTrue(element("credits.title").waitForExistence(timeout: 5))
        XCTAssertTrue(element("credits.logo").exists)
        attachScreenshot("Credits")
        element("credits.close").tap()

        tapWhenReady("catalog.help")
        XCTAssertTrue(element("help.topic.install").waitForExistence(timeout: 5))
        XCTAssertTrue(element("help.answer.install").exists)
        attachScreenshot("How to Use")
        element("help.close").tap()

        tapWhenReady("catalog.version")
        XCTAssertTrue(element("version.feature.entry").waitForExistence(timeout: 5))
        XCTAssertTrue(element("version.build").exists)
        attachScreenshot("App Version")
        element("version.close").tap()

        tapWhenReady("catalog.preferences")
        XCTAssertTrue(element("preferences.status").waitForExistence(timeout: 5))
        attachScreenshot("Preferences")
        element("preferences.close").tap()
    }

    func testPreferencesFromStartReachesTheLogoAndAppearance() {
        XCTAssertTrue(element("start.secondary").waitForExistence(timeout: 10))
        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.status").waitForExistence(timeout: 5))

        let appearance = app.segmentedControls["preferences.appearance"]
        XCTAssertTrue(appearance.exists)
        appearance.buttons["Dark"].tap()
        XCTAssertTrue(appearance.buttons["Dark"].isSelected)
        appearance.buttons["System"].tap()
        XCTAssertTrue(appearance.buttons["System"].isSelected)

        // Haptics sits in System, above System Settings, and only on iPhone.
        let systemSettings = element("preferences.systemSettings")
        // Swipe inside the page: a swipe from the window's lower edge on a short screen goes Home.
        let page = element("preferences.content")
        func scrollDown() {
            page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: page.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)))
        }
        for _ in 0..<6 where !systemSettings.isHittable { scrollDown() }
        XCTAssertTrue(systemSettings.isHittable)
        let haptics = element("preferences.haptics")
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertTrue(haptics.exists)
            XCTAssertLessThan(haptics.frame.minY, systemSettings.frame.minY)
        } else {
            XCTAssertFalse(haptics.exists)
        }

        let logo = element("preferences.logo")
        for _ in 0..<8 where !logo.isHittable { scrollDown() }
        XCTAssertTrue(logo.isHittable)
        attachScreenshot("Preferences Logo")

        logo.press(forDuration: 1.0)
        XCTAssertTrue(element("credits.title").waitForExistence(timeout: 5))
        element("credits.close").tap()
        XCTAssertTrue(logo.waitForExistence(timeout: 5))
    }

    func testHelpSearchFiltersTopics() {
        openCatalog()
        element("catalog.help").tap()
        XCTAssertTrue(element("help.topic.install").waitForExistence(timeout: 5))

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("haptics")
        XCTAssertTrue(element("help.topic.haptics").waitForExistence(timeout: 5))
        XCTAssertFalse(element("help.topic.install").exists)
    }

    func testLogoPageAndBuildingBlocks() {
        openCatalog()
        element("catalog.logo").tap()
        XCTAssertTrue(element("logo.mark").waitForExistence(timeout: 5))
        attachScreenshot("Logo")
        app.navigationBars.buttons.firstMatch.tap()

        tapWhenReady("catalog.elements")
        XCTAssertTrue(element("elements.counter").waitForExistence(timeout: 5))
        element("elements.counter").tap()
        element("elements.counter").tap()
        XCTAssertEqual(element("elements.counter").label, "Tap Me, 2")
        attachScreenshot("Rows and Controls")
    }

    func testStartRowReplaysTheOpening() {
        openCatalog()
        element("catalog.start").tap()
        XCTAssertTrue(element("catalog.start").waitForNonExistence(timeout: 5))
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
    }

    // MARK: Helpers

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    private func openCatalog() {
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        element("start.primary").tap()
        XCTAssertTrue(element("catalog.logo").waitForExistence(timeout: 5))
    }

    /// The catalog is briefly covered while the sheet above it leaves.
    private func tapWhenReady(_ identifier: String) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        let deadline = Date().addingTimeInterval(5)
        while !target.isHittable, Date() < deadline { usleep(100_000) }
        target.tap()
    }

    private func attachScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
