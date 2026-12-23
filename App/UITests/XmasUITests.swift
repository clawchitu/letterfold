import XCTest

/// The Christmas card (docs/xmas-1.1.1.md), played with real drags and taps from the generated shortest solutions (XmasPlan.swift).
final class XmasUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { app?.terminate() }
    private var app: XCUIApplication!
    private var board: FoldDriver { FoldDriver(app: app, vertical: true) }

    private let inner = ProcessInfo.processInfo.environment["LF_INNER"] == "1"
    private func shut() { let at = { (c: Int) in Double(self.tile(c, 1).frame.midX / self.app.frame.width) }; board.dragX(at(6), at(0)) }
    private func launch(_ args: [String], reset: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = (reset ? ["-resetProgress", "YES", "-resetCard", "YES"] : []) + ["-today", "2026-12-24", "-noOpener", "YES", "-noSlips", "YES",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-set.music", "NO", "-probe", "YES"] + args
        // TEST_RUNNER_LF_INNER=1: the Duo's inner display (its crease on the hinge), played in the outer window (DuoUITests)
        if inner { app.launchArguments += ["-duoInnerSim", "YES"] }
        app.launchQuietly()
    }
    private func keep(_ name: String) {
        let s = XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: s); a.name = name; a.lifetime = .keepAlways; add(a)
        if let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty {
            try? s.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }
    private func tile(_ c: Int, _ r: Int) -> XCUIElement { app.descendants(matching: .any)["tile-\(c)-\(r)"] }
    private var fold: XCUIElement { app.buttons["card.fold"] }
    private func wait(_ what: String, _ seconds: Double = 6, _ ok: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { if ok() { return }; usleep(150_000) }
        XCTFail(what)
    }
    private func play(_ id: String, byButton: Bool = false) throws {
        for a in try XCTUnwrap(xmasPlan.first { $0.id == id }).acts {
            switch a {
            case let .walk(c, r, n): XCTAssertTrue(tile(c, r).waitForExistence(timeout: 4), "\(id) \(c),\(r)"); tile(c, r).tap(); usleep(useconds_t(300_000 + 260_000 * n))
            case .close:
                if byButton { fold.tap() } else { shut() }
                wait("\(id) shut") { board.phys() == 0 }
            case .open:
                if byButton { fold.tap() } else { board.dragX(0.3, 0.95) }
                wait("\(id) open") { board.phys() == 180 }
            default: XCTFail("\(a)")
            }
        }
    }

    /// From the blue card on the cover through its own cover and all four levels to the closing picture, by dragging; then out,
    /// in again (it opens on the picture), and once more from the start.
    func testFromTheCoverToTheEnding() throws {
        launch([])
        let card = app.buttons["cover.card"]
        XCTAssertTrue(card.waitForExistence(timeout: 15)); card.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 8)); sleep(1); keep("xmas-cover"); app.buttons["card.open"].tap()
        sleep(2); keep("xmas-opened")
        for (i, lv) in xmasPlan.enumerated() {
            XCTAssertTrue(app.descendants(matching: .any)["level.name"].waitForExistence(timeout: 6))
            wait("level \(i + 1)") { app.descendants(matching: .any)["level.name"].label.contains("Page \(i + 1) of 4") }
            usleep(900_000)
            if !inner { XCTAssertGreaterThanOrEqual(tile(3, 1).frame.width, 44) }   // (the outer window is too narrow for the inner layout)
            try play(lv.id)
            if i < 3 {
                XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "\(lv.id) won")
                keep("xmas-\(i + 1)-won")
                app.buttons["win.next"].tap()
            }
        }
        XCTAssertTrue(app.descendants(matching: .any)["card.ending"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.descendants(matching: .any)["card.ending"].label, "The other half is on your side.")
        sleep(1); keep("xmas-ending-drawing"); sleep(5); keep("xmas-ending")
        XCTAssertTrue(app.buttons["card.send"].isHittable)
        app.buttons["card.back"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 8)); sleep(1); card.tap()
        XCTAssertTrue(app.descendants(matching: .any)["card.ending"].waitForExistence(timeout: 8), "it opens on the picture"); sleep(2)
        app.buttons["card.again"].tap()
        XCTAssertTrue(fold.waitForExistence(timeout: 6))
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].label.contains("Page 1 of 4"))
    }

    /// Tapping her on the open card says why not and lights the button; level 3's stone sends him home and the card opens itself;
    /// left alone the card gives one step by itself; a card put down is taken up where it was left.
    func testWhatTheCardSays() throws {
        launch(["-screen", "card", "-cardLevel", "1"])
        XCTAssertTrue(fold.waitForExistence(timeout: 15)); sleep(1)
        let her = try XCTUnwrap((0..<8).flatMap { c in (0..<7).map { (c, $0) } }.first { tile($0.0, $0.1).exists && tile($0.0, $0.1).label.contains("she is here") })
        tile(her.0, her.1).tap()
        XCTAssertTrue(probe("said").contains("can’t cross while it’s open"), probe("said")); usleep(200_000)
        keep("xmas-crease")
        app.terminate()

        launch(["-screen", "card", "-cardLevel", "3"])
        XCTAssertTrue(fold.waitForExistence(timeout: 15)); sleep(1)
        let snow = tile(1, 2).label, bare = tile(1, 1).label
        shut()
        keep("xmas-crushed")
        wait("opens by itself") { board.phys() == 180 }
        wait("crushed: \(probe("said"))") { probe("said").contains("stone came down") }
        XCTAssertEqual(tile(1, 2).label, snow); XCTAssertEqual(tile(1, 1).label, bare)
        XCTAssertTrue(tile(0, 1).label.contains("you are here"), tile(0, 1).label)
        app.terminate()

        launch(["-screen", "card", "-fold.xmas.solved", "(xmas.1)", "-hintAfter", "3"])
        XCTAssertTrue(fold.waitForExistence(timeout: 15))
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].label.contains("Page 2 of 4"), "the first level not yet solved")
        wait("a hint by itself", 9) { probe("said").contains("Close the card") }
        keep("xmas-hint")
    }
    /// Starting over and undo set the clocks of 「?」 and of the hint that comes by itself going again.
    func testTheHintComesAfterStartingOverAndUndo() {
        for id in ["restart", "undo"] {
            launch(["-screen", "card", "-cardLevel", "3", "-buttonControl", "YES", "-hintAfter", "12"])
            XCTAssertTrue(fold.waitForExistence(timeout: 15))
            tile(1, 1).tap()
            wait("「?」 is awake") { app.buttons["hint"].isEnabled }
            app.buttons[id].tap()
            wait("\(id): \(probe("said"))", 3) { probe("said").contains(id == "undo" ? "Undone" : "Started over") }
            wait("a hint after \(id)", 18) { probe("said").contains("Walk to") }
            app.terminate()
        }
    }
    private func probe(_ key: String) -> String {
        app.descendants(matching: .any)["card.probe.\(key)"].value as? String ?? ""
    }

    /// Button control: no drags. And the wandering way up: one tap on her from the foot of the finished tree.
    func testByButtonsAndOneTapUpTheTree() throws {
        launch(["-screen", "card", "-cardLevel", "3", "-buttonControl", "YES"])
        XCTAssertTrue(fold.waitForExistence(timeout: 15)); sleep(1)
        XCTAssertTrue(app.buttons["walk.tab"].isHittable); XCTAssertFalse(app.buttons["undo"].isEnabled)
        try play("xmas.3", byButton: true)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8)); app.buttons["win.next"].tap()
        sleep(1)
        for c in [5, 6, 7] { tile(c, 6).tap(); usleep(600_000) }
        app.buttons["undo"].tap(); usleep(400_000)
        XCTAssertTrue(tile(6, 6).label.contains("you are here")); tile(7, 6).tap(); usleep(600_000)
        fold.tap(); wait("shut") { board.phys() == 0 }
        tile(0, 5).tap(); usleep(600_000)
        fold.tap(); wait("open") { board.phys() == 180 }
        fold.tap(); wait("shut") { board.phys() == 0 }
        tile(3, 0).tap()
        XCTAssertTrue(app.descendants(matching: .any)["card.ending"].waitForExistence(timeout: 15))
    }

    /// The card writes nothing of the book's: its progress, slips, openers and rule cards are what they were, and the book writes
    /// nothing of the card's.
    func testTheBookAndTheCardKeepTheirOwnSaves() throws {
        launch(["-screen", "card", "-cardLevel", "1"])
        XCTAssertTrue(fold.waitForExistence(timeout: 15)); sleep(1)
        let before = probe("book")
        XCTAssertFalse(before.contains("fold.xmas"), before)
        try play("xmas.1", byButton: true)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8))
        app.buttons["win.next"].tap(); sleep(1)
        fold.tap(); wait("shut") { board.phys() == 0 }
        wait("card saved") { probe("card").contains("xmas.1") }
        XCTAssertEqual(probe("book"), before)
        app.terminate()

        // the book as it was: nothing delivered, and the card kept on the map
        launch(["-screen", "map"], reset: false)
        XCTAssertTrue(app.buttons["map.card"].waitForExistence(timeout: 15) || { app.swipeUp(); return app.buttons["map.card"].waitForExistence(timeout: 4) }())
    }
}
