import XCTest

/// Opens every component in the example the way a person would.
@MainActor
final class InterfaceKitUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        // Each test starts from the standard sheet placement, whatever an earlier one chose.
        app.launchArguments += ["-ResetPlacement", "YES"]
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

    /// Credits open from the mark in Preferences, never from the one on Start.
    func testHoldingTheMarkOnStartOpensNothing() {
        let mark = element("launch.kaizosha")
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 5))
        mark.press(forDuration: 1.2)
        XCTAssertFalse(element("credits.title").waitForExistence(timeout: 2))
        XCTAssertTrue(element("start.primary").isHittable)
    }

    /// Turned while Preferences is open, Start is already on its side beneath
    /// the mark when Preferences closes, and stays there: it never shows on its
    /// side for a moment and turns back upright.
    func testClosingASheetOnItsSideLeavesStartBeneathTheMark() throws {
        try skipUnlessItTurns()
        let window = app.windows.firstMatch
        XCTAssertTrue(element("start.secondary").waitForExistence(timeout: 10))
        defer { XCUIDevice.shared.orientation = .portrait }
        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.status").waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .landscapeLeft
        wait(for: [expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: nil)],
             timeout: 10)
        attachScreenshot("Preferences on Its Side")
        element("preferences.close").tap()
        let mark = element("launch.kaizosha"), header = element("start.header")
        let stacked = NSPredicate { _, _ in
            window.frame.width > window.frame.height && mark.frame.midY < header.frame.minY
        }
        wait(for: [expectation(for: stacked, evaluatedWith: nil)], timeout: 10)
        let turnedBack = expectation(for: NSPredicate { _, _ in window.frame.height > window.frame.width }, evaluatedWith: nil)
        turnedBack.isInverted = true
        wait(for: [turnedBack], timeout: 3)
        attachScreenshot("Start on Its Side")
    }

    /// Turned on its side, Start stays beneath the mark, never beside it, with
    /// all of it in reach. On an iPhone it is a normal sheet that fills the
    /// short window.
    func testLandscapeKeepsStartBeneathTheMark() throws {
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.landscapeLeft, .landscapeRight] {
            XCUIDevice.shared.orientation = orientation
            let window = app.windows.firstMatch
            let mark = element("launch.kaizosha"), header = element("start.header")
            let primary = element("start.primary"), secondary = element("start.secondary")
            let turned = expectation(for: NSPredicate { _, _ in
                window.frame.width > window.frame.height && mark.frame.midY < header.frame.minY
            }, evaluatedWith: nil)
            wait(for: [turned], timeout: 10)
            // Start may still be moving to its place beneath the mark.
            wait(for: [expectation(for: NSPredicate { _, _ in primary.isHittable && secondary.isHittable }, evaluatedWith: nil)],
                 timeout: 5)
            XCTAssertEqual(mark.frame.midX, window.frame.midX, accuracy: 12)
            XCTAssertEqual(primary.frame.midY, secondary.frame.midY, accuracy: 0.5)
            XCTAssertTrue(primary.isHittable && secondary.isHittable)
            let legal = element("start.privacy")
            XCTAssertTrue(legal.isHittable)
            XCTAssertLessThan(secondary.frame.maxY, element("start.studio").frame.minY)
            XCTAssertLessThanOrEqual(legal.frame.maxY, window.frame.maxY)
            attachScreenshot("Start Landscape \(orientation.rawValue)")
        }

        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.status").waitForExistence(timeout: 5))
        // On its side, Preferences opens normally, in the middle of the window.
        waitUntilSheetIsCentered()
        XCTAssertFalse(element("start.primary").exists, "Start is hidden from VoiceOver while covered.")
        attachScreenshot("Preferences Landscape")
        element("preferences.close").tap()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 5))

        XCUIDevice.shared.orientation = .portrait
        let mark = element("launch.kaizosha"), primary = element("start.primary")
        let upright = expectation(for: NSPredicate { _, _ in mark.frame.maxY < primary.frame.minY }, evaluatedWith: nil)
        wait(for: [upright], timeout: 10)
        attachScreenshot("Start Upright Again")
    }

    /// Upright, Preferences is centered: across the bottom of an iPhone, and a
    /// page in the middle of an iPad.
    func testUprightPreferencesIsCentered() {
        XCTAssertTrue(element("start.secondary").waitForExistence(timeout: 10))
        element("start.secondary").tap()
        XCTAssertTrue(element("preferences.status").waitForExistence(timeout: 5))
        waitUntilSheetIsCentered()
        attachScreenshot("Preferences Upright")
    }

    /// A choice on the Sheet Placement page moves the sheets already open.
    func testPlacementChoicesMoveOpenSheets() throws {
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        defer { XCUIDevice.shared.orientation = .portrait }
        XCUIDevice.shared.orientation = .landscapeLeft
        let window = app.windows.firstMatch
        wait(for: [expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: nil)], timeout: 10)
        openCatalog()
        waitUntilSheetIsCentered()
        element("catalog.placement").tap()
        // On its side Start stays beneath the mark, so the window is compact or regular as upright.
        let row = window.horizontalSizeClass == .regular ? "placement.regular" : "placement.compact"
        XCTAssertTrue(element(row).waitForExistence(timeout: 5))
        XCTAssertFalse(element("placement.beside").exists)
        XCTAssertEqual(element("placement.preset").label, "Use, Standard")

        choose("Trailing Edge", from: row)
        waitUntilSheetStandsAtTheTrailingEdge()
        XCTAssertEqual(element("placement.preset").label, "Use, Your Own")
        attachScreenshot("Catalog at the Trailing Edge")

        choose("Standard", from: "placement.preset")
        waitUntilSheetIsCentered()
        attachScreenshot("Catalog as a Page")
    }

    /// A sheet that opens normally is centered: across an iPhone, a page on an iPad.
    private func waitUntilSheetIsCentered() {
        let window = app.windows.firstMatch
        let centered = expectation(for: NSPredicate { _, _ in
            abs(self.app.navigationBars.firstMatch.frame.midX - window.frame.midX) < 2
        }, evaluatedWith: nil)
        wait(for: [centered], timeout: 5)
    }

    /// The top sheet stands in the trailing half of a turned window. On an
    /// iPhone it stops at the safe area, short of the edge.
    private func waitUntilSheetStandsAtTheTrailingEdge() {
        let window = app.windows.firstMatch
        let trailing = expectation(for: NSPredicate { _, _ in
            let bar = self.app.navigationBars.firstMatch.frame
            return window.frame.width > window.frame.height && bar.midX > window.frame.midX + window.frame.width * 0.15
        }, evaluatedWith: nil)
        wait(for: [trailing], timeout: 5)
    }

    private func choose(_ title: String, from row: String) {
        element(row).tap()
        let choice = app.buttons[title].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
    }

    /// Pulling Start away takes the mark with it, and the opening plays again.
    /// On an iPhone on its side Start fills the screen, as a normal sheet does
    /// there, and stays put.
    func testPullingStartAwayReplaysTheOpeningInLandscape() throws {
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
        pullStartAway()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let window = app.windows.firstMatch
        let turned = expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: nil)
        wait(for: [turned], timeout: 10)
        pullStartAway()
    }

    /// Turned on its side and upright again, Start still closes when pulled
    /// down, however many times it has turned.
    func testPullingStartAwayAfterTurningBackUpright() throws {
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
        let window = app.windows.firstMatch, mark = element("launch.kaizosha"), primary = element("start.primary")
        defer { XCUIDevice.shared.orientation = .portrait }
        // On one side, on the other, and turned straight over from one side to the other first.
        let journeys: [[UIDeviceOrientation]] = [[.landscapeLeft], [.landscapeRight], [.landscapeLeft, .landscapeRight], [.landscapeRight, .landscapeLeft]]
        for journey in journeys {
            for orientation in journey {
                XCUIDevice.shared.orientation = orientation
                wait(for: [expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: nil)],
                     timeout: 10)
                // A half turn keeps the window's size, so give it time to finish.
                sleep(1)
            }
            XCUIDevice.shared.orientation = .portrait
            wait(for: [expectation(for: NSPredicate { _, _ in
                window.frame.height > window.frame.width && mark.frame.maxY < primary.frame.minY && primary.isHittable
            }, evaluatedWith: nil)], timeout: 10)
            pullStartAway()
        }
        // A quick wobble: back upright before the turn to the side has finished.
        XCUIDevice.shared.orientation = .landscapeRight
        XCUIDevice.shared.orientation = .portrait
        wait(for: [expectation(for: NSPredicate { _, _ in
            window.frame.height > window.frame.width && mark.frame.maxY < primary.frame.minY && primary.isHittable
        }, evaluatedWith: nil)], timeout: 10)
        sleep(1)
        pullStartAway()
    }

    /// On an iPhone, the mark keeps its place in the middle above Start however
    /// it is turned: from upright, or straight over from one side to the other.
    func testMarkStaysAboveStartHoweverItTurns() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .phone, "Turns an iPhone.")
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        let window = app.windows.firstMatch, mark = element("launch.kaizosha")
        let header = element("start.header"), primary = element("start.primary")
        defer { XCUIDevice.shared.orientation = .portrait }
        let turns: [UIDeviceOrientation] = [.landscapeLeft, .landscapeRight, .landscapeLeft, .portrait, .landscapeRight, .portrait, .landscapeLeft]
        for orientation in turns {
            XCUIDevice.shared.orientation = orientation
            let onItsSide = orientation.isLandscape
            let placed = NSPredicate { _, _ in
                (window.frame.width > window.frame.height) == onItsSide
                    && mark.frame.midY < header.frame.minY
                    && abs(mark.frame.midX - window.frame.midX) < 12
                    && primary.isHittable
            }
            wait(for: [expectation(for: placed, evaluatedWith: nil)], timeout: 10)
            // It stays there once the turn has settled.
            sleep(1)
            XCTAssertTrue(placed.evaluate(with: nil), "The mark left its place above Start after turning \(orientation.rawValue).")
            attachScreenshot("Turned \(orientation.rawValue)")
        }
    }

    /// On its side, pulling Start away closes it too, with the mark above it,
    /// except on an iPhone, where Start fills the screen there and stays put.
    func testPullingStartAwayOnEachSide() throws {
        try skipUnlessItTurns()
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
        let window = app.windows.firstMatch
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.landscapeRight, .landscapeLeft] {
            XCUIDevice.shared.orientation = orientation
            wait(for: [expectation(for: NSPredicate { _, _ in window.frame.width > window.frame.height }, evaluatedWith: nil)],
                 timeout: 10)
            pullStartAway()
        }
    }


    private func pullStartAway() {
        // Start is counted once it has finished rising, a moment after its header appears.
        wait(for: [expectation(for: NSPredicate { [self] _, _ in openingCount > 0 }, evaluatedWith: nil)], timeout: 10)
        let openings = openingCount
        let header = element("start.header"), resting = header.frame
        // A swipe across the headline alone is too short to carry a tall sheet away.
        header.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.3)).press(
            forDuration: 0.05,
            thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.94)),
            withVelocity: .fast,
            thenHoldForDuration: 0
        )
        // A sheet that fills an iPhone's screen on its side is not pulled down.
        if app.windows.firstMatch.verticalSizeClass == .compact {
            sleep(1)
            XCTAssertEqual(openingCount, openings, "Start left a screen it fills.")
            XCTAssertEqual(header.frame, resting, "Start moved under the pull.")
            return
        }
        let replayed = expectation(for: NSPredicate { [self] _, _ in openingCount == openings + 1 }, evaluatedWith: nil)
        wait(for: [replayed], timeout: 10)
        XCTAssertTrue(element("start.primary").waitForExistence(timeout: 10))
        XCTAssertTrue(element("launch.kaizosha").exists)
    }

    /// How often Start has risen, which the example notes on its square button.
    private var openingCount: Int {
        Int((element("start.secondary").value as? String ?? "").filter(\.isNumber)) ?? 0
    }

    /// The signature at the end of Credits stretches when pulled and springs
    /// back, without closing Credits or scrolling it.
    func testSignatureCanBeDragged() {
        XCUIDevice.shared.orientation = .portrait
        openCatalog()
        element("catalog.credits").tap()
        let signature = element("credits.signature")
        XCTAssertTrue(signature.waitForExistence(timeout: 5))
        for _ in 0..<4 where !signature.isHittable { app.swipeUp() }
        XCTAssertTrue(signature.wait(for: \.isHittable, toEqual: true, timeout: 5))
        attachScreenshot("Signature")
        let resting = signature.frame
        signature.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.05,
            thenDragTo: signature.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 2.5)),
            withVelocity: .slow,
            thenHoldForDuration: 1.5
        )
        XCTAssertTrue(element("credits.title").exists, "Dragging the signature should not close Credits.")
        XCTAssertEqual(signature.frame.midY, resting.midY, accuracy: 1, "Dragging the signature should not scroll Credits.")
        attachScreenshot("Signature After a Drag")
    }

    func testCatalogOpensEachSheet() {
        openCatalog()
        attachScreenshot("Catalog")

        element("catalog.credits").tap()
        XCTAssertTrue(element("credits.title").waitForExistence(timeout: 5))
        XCTAssertTrue(element("credits.logo").exists)
        XCTAssertTrue(element("credits.signature").exists, "The signature should sit beneath the paragraphs.")
        XCTAssertEqual(element("credits.signature").label, "kon")
        XCTAssertEqual(element("credits.footer").label, "From me comes the future", "VoiceOver should read the footer in sentence case.")
        XCTAssertGreaterThan(element("credits.footer").frame.minY, element("credits.signature").frame.maxY)
        // The signature writes itself in over a moment and a half, then dries.
        Thread.sleep(forTimeInterval: 0.6)
        attachScreenshot("Credits signing")
        Thread.sleep(forTimeInterval: 2.4)
        attachScreenshot("Credits")

        // The name in brackets opens a menu of ways to reach its owner, usernames beneath.
        let name = element("credits.contact")
        XCTAssertTrue(name.waitForExistence(timeout: 2))
        XCTAssertEqual(name.label, "Kaizō Konpaku")
        let paragraph = element("credits.paragraph.2").frame
        XCTAssertTrue(paragraph.contains(CGPoint(x: name.frame.midX, y: name.frame.midY)), "The button should lie over the name in its paragraph.")
        name.tap()
        XCTAssertTrue(element("credits.contact.popover").waitForExistence(timeout: 3), "A tap on the name should open the popover.")
        XCTAssertEqual(element("credits.contact.0").label, "Email")
        XCTAssertEqual(element("credits.contact.0").value as? String, "kon@kaizosha.org", "Each link should show its username beneath.")
        XCTAssertEqual(element("credits.contact.7").label, "GitHub")
        XCTAssertEqual(element("credits.contact.7").value as? String, "@KaizoKonpaku")
        XCTAssertLessThan(element("credits.contact.popover").frame.width, app.frame.width, "On iPhone too it should stay a popover, not a sheet.")
        Thread.sleep(forTimeInterval: 0.6)
        attachScreenshot("Credits contact")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(element("credits.contact.popover").waitForNonExistence(timeout: 3))

        // The company's name opens its own.
        let company = element("credits.contact.name.1")
        XCTAssertEqual(company.label, "Kaizōsha")
        company.tap()
        XCTAssertTrue(element("credits.contact.popover").waitForExistence(timeout: 3))
        XCTAssertEqual(element("credits.contact.0").value as? String, "contact@kaizosha.org")
        XCTAssertFalse(element("credits.contact.4").exists)
        Thread.sleep(forTimeInterval: 0.6)
        attachScreenshot("Credits company")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        XCTAssertTrue(element("credits.contact.popover").waitForNonExistence(timeout: 3))
        element("credits.close").tap()

        tapWhenReady("catalog.help")
        XCTAssertTrue(element("help.topic.install").waitForExistence(timeout: 5))
        XCTAssertTrue(element("help.answer.install").exists)
        attachScreenshot("How to Use")
        element("help.close").tap()

        tapWhenReady("catalog.version")
        XCTAssertTrue(element("version.feature.subscriptionSheet").waitForExistence(timeout: 5))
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
        XCTAssertEqual(appearance.buttons.allElementsBoundByIndex.map(\.label), ["Light", "System", "Dark"])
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

        // A folded iPhone Duo shows a Search button in its side bar; the field opens from it.
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.buttons["Search"].firstMatch.tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("haptics")
        XCTAssertTrue(element("help.topic.haptics").waitForExistence(timeout: 5))
        XCTAssertFalse(element("help.topic.install").exists)
    }

    func testSearchMicrophoneFillsTheField() {
        openCatalog()
        element("catalog.help").tap()
        XCTAssertTrue(element("help.topic.install").waitForExistence(timeout: 5))
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 2) { app.buttons["Search"].firstMatch.tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        // The example types a sample instead of listening.
        let microphone = element("search.dictation")
        XCTAssertTrue(microphone.waitForExistence(timeout: 5), "An empty search field should offer the microphone.")
        microphone.tap()
        XCTAssertTrue(element("help.topic.haptics").waitForExistence(timeout: 5))
        XCTAssertFalse(element("help.topic.install").exists)
        attachScreenshot("Search microphone")
    }

    func testLogoPageAndBuildingBlocks() {
        openCatalog()
        element("catalog.logo").tap()
        XCTAssertTrue(element("logo.mark").waitForExistence(timeout: 5))
        XCTAssertTrue(element("logo.emblem").exists, "The page should show an app's emblem too.")
        attachScreenshot("Logo")
        // The navigation bar holds Back, or the side bar on a folded iPhone Duo.
        let back = app.navigationBars.buttons.firstMatch
        (back.exists ? back : element("BackButton")).tap()

        tapWhenReady("catalog.elements")
        XCTAssertTrue(element("elements.counter").waitForExistence(timeout: 5))
        element("elements.counter").tap()
        element("elements.counter").tap()
        XCTAssertEqual(element("elements.counter").label, "Tap Me, 2")
        tapWhenReady("elements.ask")
        XCTAssertTrue(element("elements.ask.confirm").wait(for: \.isHittable, toEqual: true, timeout: 5))
        let ask = element("elements.ask.confirm").frame, cancel = element("elements.ask.confirm.cancel").frame
        XCTAssertEqual(ask.midY, cancel.midY, accuracy: 1, "Cancel stands beside the action.")
        XCTAssertLessThan(cancel.maxX, ask.minX)
        attachScreenshot("Action sheet")
        tapWhenReady("elements.ask.confirm.cancel")
        XCTAssertTrue(element("elements.ask.confirm").waitForNonExistence(timeout: 5))
        XCTAssertEqual(element("elements.ask").label, "Asks First, Off")
        tapWhenReady("elements.ask")
        tapWhenReady("elements.ask.confirm")
        XCTAssertTrue(element("elements.ask.confirm").waitForNonExistence(timeout: 5))
        XCTAssertEqual(element("elements.ask").label, "Asks First, On")
        tapWhenReady("elements.name")
        XCTAssertTrue(element("elements.name.field").waitForExistence(timeout: 5))
        element("elements.name.field").typeText("Alex")
        tapWhenReady("elements.name.save")
        XCTAssertTrue(element("elements.name.field").waitForNonExistence(timeout: 5))
        XCTAssertEqual(element("elements.name").label, "Asks for a Name, Alex")
        // The system's segments: each as wide as the longest, and the chosen one reports itself as selected.
        let picker = element("elements.picker")
        if !picker.isHittable { app.swipeUp() }
        let short = picker.buttons["S"], medium = picker.buttons["Medium"], long = picker.buttons["Extra Large"]
        XCTAssertTrue(medium.waitForExistence(timeout: 5))
        XCTAssertTrue(medium.isSelected)
        XCTAssertEqual(short.frame.width, long.frame.width, accuracy: 1)
        long.tap()
        XCTAssertTrue(long.wait(for: \.isSelected, toEqual: true, timeout: 3))
        XCTAssertFalse(medium.isSelected)
        attachScreenshot("Rows and Controls")
    }

    func testStartRowReplaysTheOpening() {
        openCatalog()
        element("catalog.start").tap()
        XCTAssertTrue(element("catalog.start").waitForNonExistence(timeout: 5))
        XCTAssertTrue(element("start.header").waitForExistence(timeout: 10))
    }

    /// The plans rise over the emblem, take it to their headline as they are pulled up, and give way to Credits once
    /// something was bought.
    func testSubscriptionSheet() {
        openCatalog()
        let row = element("catalog.subscription")
        while !row.isHittable { app.swipeUp() }
        row.tap()
        let subscribe = element("subscription.subscribe"), emblem = element("subscription.emblem")
        XCTAssertTrue(subscribe.waitForExistence(timeout: 5))
        XCTAssertTrue(emblem.waitForExistence(timeout: 3))
        XCTAssertEqual(subscribe.label, "Subscribe to Example Annual, $14.99")
        Thread.sleep(forTimeInterval: 1)
        attachScreenshot("Subscription")

        let headline = element("subscription.headline")
        XCTAssertLessThan(emblem.frame.midY, headline.frame.minY, "At half height the emblem stands above the plans.")
        let grip = headline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        grip.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
        let beside = NSPredicate { _, _ in
            emblem.frame.minX > headline.frame.maxX - 8 && abs(emblem.frame.midY - headline.frame.midY) < 24
        }
        wait(for: [expectation(for: beside, evaluatedWith: nil)], timeout: 6)
        for name in ["Nearby", "Pronunciation", "Transcript", "Privacy"] {
            Thread.sleep(forTimeInterval: name == "Nearby" ? 2.5 : 7.1)
            attachScreenshot("Subscription Scene \(name)")
        }

        element("subscription.plan").buttons["Lifetime"].tap()
        XCTAssertTrue(subscribe.wait(for: \.label, toEqual: "Buy Example Lifetime, $39.99", timeout: 3))
        attachScreenshot("Subscription Lifetime")
        subscribe.tap()
        XCTAssertTrue(element("credits.title").waitForExistence(timeout: 6))
        XCTAssertTrue(emblem.waitForNonExistence(timeout: 2), "The emblem leaves with the plans.")
        attachScreenshot("Subscription Thanks")
        element("credits.close").tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    /// It closes with its button, and by itself once a restored purchase is found.
    func testSubscriptionCloses() {
        openCatalog()
        let row = element("catalog.subscription")
        while !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element("subscription.subscribe").waitForExistence(timeout: 5))
        element("subscription.close").tap()
        XCTAssertTrue(element("subscription.subscribe").waitForNonExistence(timeout: 5))
        XCTAssertTrue(element("subscription.emblem").waitForNonExistence(timeout: 2), "The emblem leaves with its sheet.")
        tapWhenReady("catalog.subscription")
        XCTAssertTrue(element("subscription.restore").waitForExistence(timeout: 5))
        element("subscription.restore").tap()
        XCTAssertTrue(element("subscription.subscribe").waitForNonExistence(timeout: 6))
        XCTAssertTrue(row.isHittable)
    }

    // MARK: Helpers

    /// Start has a landscape layout from iOS 27. The iPhone Duo simulator turns
    /// only from its own window, not from a test, so turn and fold it by hand.
    private func skipUnlessItTurns() throws {
        guard #available(iOS 27.0, *) else { throw XCTSkip("Start turns with every device from iOS 27.") }
        try XCTSkipIf(
            ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.contains("Duo") == true,
            "The iPhone Duo simulator turns only from Device Hub. Turn it there by hand."
        )
    }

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
