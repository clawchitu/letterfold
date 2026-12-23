import XCTest

/// Vol. 5 chapter 17's own drawings (docs/plan-1.2.md §4.1): the opener with its small book, the 「应」 slip from the crease to its bookmark
/// and back, the paper she has written on, 「等」 on the map. What the pictures look like is for eyes: TEST_RUNNER_LF_SHOTS=/dir.
final class Chapter17ArtUITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    private static let done16 = "\(Chapter16UITests.allButRiver),river"

    private func start(_ args: [String], lang: String = "zh-Hans") {
        app = XCUIApplication()
        app.launchArguments = ["-probe", "YES", "-AppleLanguages", "(\(lang))", "-AppleLocale", ["zh-Hans": "zh_CN", "en": "en_US", "ja": "ja_JP", "ko": "ko_KR"][lang]!] + args
        app.launchQuietly()
        f = FoldDriver(app: app)
    }
    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

    /// The opener holds the small book in every language; Reduce Motion shows its last frame from the start, and stays on it.
    func testOpener() {
        for (lang, name) in [("zh-Hans", "应"), ("en", "Answer"), ("ja", "応"), ("ko", "응답")] {
            start(["-resetProgress", "YES", "-startLevel", "97", "-openerHold", "YES", "-noSlips", "YES"], lang: lang)
            let opener = any("chapter.opener")
            XCTAssertTrue(opener.waitForExistence(timeout: 8), lang)
            XCTAssertTrue(opener.label.contains(name), opener.label)
            Thread.sleep(forTimeInterval: 2.8)
            shot("opener-17-\(lang)")
            app.terminate()
        }
        for (what, args) in [("rm", ["-reduceMotion", "YES"]), ("hc", ["-highContrast", "YES"]), ("ax", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])] {
            start(["-resetProgress", "YES", "-startLevel", "97", "-openerHold", "YES", "-noSlips", "YES"] + args)
            XCTAssertTrue(any("chapter.opener").waitForExistence(timeout: 8), what)
            Thread.sleep(forTimeInterval: what == "rm" ? 0.8 : 2.8)
            let first = app.screenshot().pngRepresentation
            shot("opener-17-\(what)")
            if what == "rm" {
                Thread.sleep(forTimeInterval: 1.6)
                XCTAssertEqual(still(first), still(app.screenshot().pngRepresentation), "Reduce Motion: nothing on it moves")
            }
            any("chapter.opener").tap()
            XCTAssertTrue(fold.waitForExistence(timeout: 6), "\(what): a tap leaves it")
            app.terminate()
        }
    }
    /// A small book plays once and its timeline is gone afterwards; Reduce Motion never starts one, but for ch. 11 and 12, which fade
    /// through three still frames (when each shows: OpenerClockTests).
    func testOpenerBooksStop() {
        for (what, level, args, want) in [("17", 97, [], "playing,stopped"), ("17-rm", 97, ["-reduceMotion", "YES"], "still"), ("11", 68, [], "playing,stopped"),
                                          ("11-rm", 68, ["-reduceMotion", "YES"], "playing,stopped"), ("12-rm", 73, ["-reduceMotion", "YES"], "playing,stopped")] as [(String, Int, [String], String)] {
            start(["-resetProgress", "YES", "-startLevel", "\(level)", "-openerHold", "YES", "-noSlips", "YES"] + args)
            let opener = any("chapter.opener")
            XCTAssertTrue(opener.waitForExistence(timeout: 8), what)
            let end = Date().addingTimeInterval(6)
            while Date() < end, opener.value as? String != want { usleep(100_000) }
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(opener.value as? String, want, "\(what): and it stays so")
            shot("opener-stopped-\(what)")
            app.terminate()
        }
    }

    /// The middle of the screen, where the small book is (the clock above it may turn over).
    private func still(_ png: Data) -> Data? {
        guard let c = UIImage(data: png)?.cgImage else { return nil }
        let r = CGRect(x: 0, y: c.height / 2, width: c.width, height: c.height / 3)
        return c.cropping(to: r).flatMap { UIImage(cgImage: $0).pngData() }
    }

    /// 17-1 pulls the 「应」 slip out once; the first tap on the board tucks it and is still a step she answers; the bookmark brings it back;
    /// 17-2 does not show it again.
    func testSlipComesOnceAndTheTapUnderItIsAStep() {
        start(["-resetProgress", "YES", "-startLevel", "97", "-noOpener", "YES"])
        let slip = any("slip")
        XCTAssertTrue(slip.waitForExistence(timeout: 8), "17-1 introduces her answering")
        XCTAssertTrue(slip.label.contains("应"), slip.label)
        let said = slip.value as? String ?? ""
        XCTAssertTrue(said.contains("她会走了") && said.contains("她等着；现在合上，同一叠"), said)
        Thread.sleep(forTimeInterval: 1)
        shot("slip-17-out")
        Thread.sleep(forTimeInterval: 1.5)
        shot("slip-17-film")
        any("tile-0-1").tap()
        XCTAssertTrue(slip.waitForNonExistence(timeout: 3))
        let end = Date().addingTimeInterval(4)
        while Date() < end, f.probe("me") != "0,1" { usleep(80_000) }
        XCTAssertEqual(f.probe("me"), "0,1"); XCTAssertEqual(f.probe("her"), "7,1", "she waited at the page's edge")
        XCTAssertTrue(any("slip.bookmark").waitForExistence(timeout: 3))
        shot("slip-17-bookmark")
        app.buttons["slip.bookmark"].tap()
        XCTAssertTrue(slip.waitForExistence(timeout: 3))
        app.terminate()

        start(["-startLevel", "98", "-noOpener", "YES"])
        XCTAssertTrue(fold.waitForExistence(timeout: 8))
        // on this fresh save 17-2 introduces what earlier chapters would have (its stone, its shadow), but not her again
        if slip.waitForExistence(timeout: 3) { XCTAssertFalse(slip.label.contains("应"), "seen: 17-2 does not pull it out again: \(slip.label)") }
        app.terminate()
    }

    /// The slip in the other languages, in high contrast, at the largest text and on the Duo's inner display: all of it on screen.
    func testSlipEverywhere() throws {
        let ax = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        for (what, lang, args) in [("en", "en", []), ("ja", "ja", []), ("ko", "ko", []), ("hc", "zh-Hans", ["-highContrast", "YES"]), ("rm", "zh-Hans", ["-reduceMotion", "YES"]),
                                   ("ax", "zh-Hans", ax), ("inner", "zh-Hans", ["-duoInnerSim", "YES"]), ("ax-inner", "zh-Hans", ax + ["-duoInnerSim", "YES"])] as [(String, String, [String])] {
            start(["-resetProgress", "YES", "-startLevel", "97", "-noOpener", "YES", "-slipStill", "YES"] + args, lang: lang)
            let slip = any("slip")
            XCTAssertTrue(slip.waitForExistence(timeout: 8), what)
            Thread.sleep(forTimeInterval: 1)
            shot("slip-17-\(what)")
            XCTAssertTrue(app.windows.firstMatch.frame.insetBy(dx: -0.5, dy: -0.5).contains(slip.frame), "\(what): \(slip.frame)")
            if what.hasPrefix("ax") {   // longer than the screen: it scrolls to its end under the finger, and the finger does not tuck it
                let below = try XCTUnwrap(Int(f.probe("slipBelow")), "\(what): the probe reads")
                XCTAssertGreaterThan(below, 40, "\(what): there is more text under the window")
                for _ in 0..<12 where (Int(f.probe("slipBelow")) ?? 1) > 0 {
                    slip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 0.05, thenDragTo: slip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
                }
                XCTAssertTrue(slip.exists, "scrolling is not a tap")
                Thread.sleep(forTimeInterval: 1)
                let left = try XCTUnwrap(Int(f.probe("slipBelow")), "\(what): the probe reads")
                XCTAssertTrue((-1...1).contains(left) && left < below, "\(what): the last line is in the window: \(left) of \(below)")
                shot("slip-17-\(what)-end")
            }
            app.terminate()
        }
    }

    /// 「物件」 lists it with her in its window; the finished chapter's card on the map carries 「等」.
    func testObjectsAndMapSeal() {
        start(["-fold.doneIDs", "(\(Self.done16),turn17,ride17,shut17,over17,kept17)", "-fold.slipsSeen", "(ice,slide,mirror,thaw,reply)", "-screen", "objects"])
        let row = any("objects.row.reply")
        XCTAssertTrue(any("objects.title").waitForExistence(timeout: 8))
        for _ in 0..<12 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.isHittable, "the 「应」 row")
        XCTAssertEqual(row.label, "应")
        Thread.sleep(forTimeInterval: 0.6)
        shot("objects-17")
        row.tap()
        XCTAssertTrue(any("slip").waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 1)
        shot("objects-17-slip")
        app.terminate()
        start(["-fold.doneIDs", "(\(Self.done16),turn17,ride17,shut17,over17,kept17)", "-screen", "map"])
        XCTAssertTrue(any("map.title").waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.5)
        shot("map-17-seal")
    }

    /// The paper: written on her page, flat, standing and leaning, plain in high contrast.
    func testPaper() {
        for (what, n, args) in [("flat", 101, []), ("standing", 101, ["-startAngle", "90"]), ("leaning", 98, ["-startAngle", "125"]), ("shut", 97, ["-startAngle", "180"]), ("hc", 101, ["-highContrast", "YES"]),
                                ("large", 101, ["-largeGrid", "YES"]), ("inner", 98, ["-duoInnerSim", "YES"])] as [(String, Int, [String])] {
            start(["-resetProgress", "YES", "-startLevel", "\(n)", "-noOpener", "YES", "-noSlips", "YES"] + args)
            XCTAssertTrue(fold.waitForExistence(timeout: 8), what)
            Thread.sleep(forTimeInterval: 1.5)
            shot("paper-17-\(what)")
            app.terminate()
        }
    }
}
