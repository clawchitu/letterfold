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
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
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

    /// In June, on every volume's page, for whoever solved a card level — and for nobody else.
    func testTheMapKeepsThePlayersCard() {
        let vol1 = MapUITests.ch1to6
        var app = launch("2027-06-01", ["-screen", "map", "-fold.doneIDs", "(\(vol1))"])
        XCTAssertTrue(app.buttons["map.continue"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["map.card"].exists, "not played: no card")
        app.terminate()
        app = launch("2027-06-01", ["-screen", "map", "-fold.doneIDs", "(\(vol1))", "-cardSolved", "(\"xmas.1\")"])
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
