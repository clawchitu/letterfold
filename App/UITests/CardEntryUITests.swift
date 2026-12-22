import XCTest

/// The ways into the Christmas card (docs/xmas-1.1.1.md): the blue card in the cover's fold in season, the one on the map.
final class CardEntryUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ today: String, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-resetCard", "YES", "-today", today, "-noOpener", "YES", "-noSlips", "YES",
                               "-fold.slipsIntroduced", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + extra
        app.launch()
        return app
    }
    private func keep(_ name: String) {
        let s = XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: s); a.name = name; a.lifetime = .keepAlways; add(a)
        if let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty {
            try? s.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }

    /// A brand-new player: the card is there, clear of the tag and the gear, opens, and leads back to the cover.
    func testNewPlayerOpensTheCardFromTheCover() {
        let app = launch("2026-12-24")
        let card = app.buttons["cover.card"], begin = app.buttons["cover.begin"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(begin.exists)
        XCTAssertEqual(card.label, "A Christmas Card: Half a Tree")
        XCTAssertGreaterThanOrEqual(card.frame.width, 44); XCTAssertGreaterThanOrEqual(card.frame.height, 44)
        XCTAssertTrue(app.frame.contains(card.frame), "\(card.frame)")
        XCTAssertFalse(card.frame.intersects(begin.frame)); XCTAssertFalse(card.frame.intersects(app.buttons["cover.settings"].frame))
        XCTAssertTrue(card.isHittable)
        card.tap()
        let back = app.buttons["card.back"]
        XCTAssertTrue(back.waitForExistence(timeout: 6), "the card opens")
        XCTAssertFalse(begin.exists)
        sleep(1)
        keep("card-opened")
        back.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 6), "back on the cover, the card tucked in again")
        sleep(1)
        XCTAssertTrue(card.isHittable)
        // the cover still does what it did
        begin.tap()
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].waitForExistence(timeout: 6))
    }

    func testReduceMotionOpensItToo() {
        let app = launch("2027-01-06", ["-reduceMotion", "YES"])
        let card = app.buttons["cover.card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        XCTAssertTrue(app.buttons["card.back"].waitForExistence(timeout: 6))
    }

    func testOutOfSeasonThereIsNoCard() {
        for day in ["2026-11-30", "2027-01-07"] {
            let app = launch(day)
            XCTAssertTrue(app.buttons["cover.begin"].waitForExistence(timeout: 10))
            XCTAssertFalse(app.buttons["cover.card"].exists, day)
            app.terminate()
        }
    }

    /// No address yet: straight to the system's share sheet. With one: an optional name first.
    func testSendingTheCard() {
        var app = launch("2026-12-24", ["-cardSend", "YES"])
        let send = app.buttons["card.send"], sheet = app.descendants(matching: .any)["ActivityListView"]
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        send.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), "the share sheet")
        XCTAssertFalse(app.textFields["card.name"].exists)
        sleep(2); keep("share-sheet")
        app.terminate()
        app = launch("2026-12-24", ["-cardSend", "YES", "-cardBase", "https://example.com/card/"])
        XCTAssertTrue(send.waitForExistence(timeout: 10))
        send.tap()
        let name = app.textFields["card.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 6))
        name.tap(); name.typeText("Ann")
        keep("share-name")
        app.buttons["card.go"].tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: 15), "then the share sheet, with the link")
        sleep(2); keep("share-sheet-link")
    }

    /// Volumes 1 and 2 at the largest text size: the map's card takes the whole width.
    func testMapCardAtTheLargestTextSize() {
        let app = launch("2027-06-01", ["-screen", "map", "-fold.doneIDs", "(bridge)", "-fold.xmas.solved", "(\"xmas.1\")", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let card = app.buttons["map.card"], go = app.buttons["map.continue"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        for _ in 0..<12 where card.frame.maxY > go.frame.minY { app.swipeUp() }
        sleep(1); keep("map-card-ax5")
        XCTAssertLessThanOrEqual(card.frame.maxY, go.frame.minY + 1, "clear of 「继续」")
    }

    /// In June, on every volume's page, for whoever solved a card level — and for nobody else.
    func testTheMapKeepsThePlayersCard() {
        let vol1 = MapUITests.ch1to6
        var app = launch("2027-06-01", ["-screen", "map", "-fold.doneIDs", "(\(vol1))"])
        XCTAssertTrue(app.buttons["map.continue"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["map.card"].exists, "not played: no card")
        app.terminate()
        app = launch("2027-06-01", ["-screen", "map", "-fold.doneIDs", "(\(vol1))", "-fold.xmas.solved", "(\"xmas.1\")"])
        let card = app.buttons["map.card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        for _ in 0..<4 where !card.isHittable || card.frame.maxY > app.buttons["map.continue"].frame.minY { app.swipeUp(velocity: .slow) }
        keep("map-card-vol2")
        XCTAssertGreaterThanOrEqual(card.frame.height, 44)
        card.tap()
        XCTAssertTrue(app.buttons["card.back"].waitForExistence(timeout: 6))
        app.buttons["card.back"].tap()
        XCTAssertTrue(app.buttons["map.continue"].waitForExistence(timeout: 6), "back to the map it came from")
        app.buttons["map.vol1"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 4), "vol. 1's page has it too")
    }
}
