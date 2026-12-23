import XCTest

/// 「走」 and the rule line keep off the squares: on the phone and the Duo's inner layout, every width of board, the largest text and
/// the extra-large squares, flat and while the page turns; and a square of the outermost column takes a tap. In a window under
/// 600 pt (all of these) 「走」 is a short tab in the top bar, in one place on every level. The ribbon needs a wide window, the real
/// inner display; the simulator boots folded, so that one is laid out at 951 × 669 and shrunk to fit (-stage). Shots:
/// TEST_RUNNER_LF_SHOTS=/dir.
final class RibbonUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    /// Two to six rows of squares (the widest squares are on the shortest boards), a third page, the trifold.
    static let boards = [43, 73, 2, 99, 16, 36, 32]

    override func setUp() { continueAfterFailure = true }

    func launch(_ n: Int, _ extra: [String], _ lang: (String, String) = ("zh-Hans", "zh_CN")) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-buttonControl", "YES",
                               "-startLevel", "\(n)", "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1] + extra
        app.launch()
        f = FoldDriver(app: app, vertical: extra.contains("-duoInnerSim"))
        XCTAssertTrue(app.buttons["walk.tab"].waitForExistence(timeout: 8), "\(n)")
        Thread.sleep(forTimeInterval: 1.2)
    }
    func squares() -> [(String, CGRect)] {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'tile-'")).allElementsBoundByIndex
            .filter { $0.exists && !$0.frame.isEmpty }.map { ($0.identifier, $0.frame) }
    }
    /// The squares a finger can reach now: extra-large squares run on under the title and the footer (two fingers scroll the book), and
    /// the inner layout, squeezed into a phone's window, runs past the window's safe edge.
    func inView() -> [(String, CGRect)] {
        let bar = app.buttons["hint"].frame, foot = app.buttons["fold.more"].frame.minY - 12
        return squares().filter { $0.1.maxX < bar.maxX - 12 && $0.1.midY > bar.maxY && $0.1.midY < foot }
    }
    func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("ribbon-\(name).png"))
    }
    func clear(_ id: String, _ what: String) {
        let r = app.descendants(matching: .any).matching(identifier: id).firstMatch.frame
        for (k, s) in squares() where s.insetBy(dx: 1, dy: 1).intersects(r) { return XCTFail("\(what): \(id) \(r) is over \(k) \(s)") }
    }

    /// The short tab: 44 × 44 to touch, and no part of that is 「?」's.
    func shortTab(_ what: String, scale: Double = 1) {
        let tab = app.buttons["walk.tab"].frame, hint = app.buttons["hint"].frame
        XCTAssertLessThan(tab.height, 60 * scale, "\(what): the short one, \(tab)")
        XCTAssertGreaterThanOrEqual(min(tab.width, tab.height), 43.99 * scale, "\(what): \(tab)")
        XCTAssertFalse(tab.insetBy(dx: 0.01, dy: 0.01).intersects(hint), "\(what): \(tab) and \(hint)")
    }

    func check(_ name: String, _ extra: [String]) {
        var first: CGRect?
        for n in Self.boards {
            launch(n, extra)
            let what = "\(name) \(n)"
            // a button, with its name, on the screen; a finger on it opens the panel and shuts it again. (Not `isHittable`: XCUITest says
            // false of it and of the footer's buttons, which all work.)
            let tab = app.buttons["walk.tab"], panel = app.buttons["step.up"]
            XCTAssertEqual(tab.label, "走", what); XCTAssertTrue(app.frame.contains(tab.frame), "\(what): \(tab.frame)")
            shortTab(what)
            XCTAssertEqual(tab.frame, first ?? tab.frame, "\(what): in the same place as on the first level"); first = first ?? tab.frame
            let finger = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: tab.frame.midX, dy: tab.frame.midY))
            finger.tap(); XCTAssertTrue(panel.waitForExistence(timeout: 2), "\(what): the panel opens")
            finger.tap(); XCTAssertTrue(panel.waitForNonExistence(timeout: 2), "\(what): and shuts")
            clear("walk.tab", what)
            shot("\(name)-\(n)")
            // the outermost column, by its outer edge: the tap reaches the board, which walks or says why not
            let before = f.probe("said") + f.probe("me")
            let right = inView().max { ($0.1.maxX, -$0.1.minY) < ($1.1.maxX, -$1.1.minY) }!
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: right.1.maxX - 5, dy: right.1.midY)).tap()
            Thread.sleep(forTimeInterval: 0.7)
            XCTAssertNotEqual(f.probe("said") + f.probe("me"), before, "\(what): \(right.0) takes the tap")
            if app.descendants(matching: .any)["toast.bubble"].exists { shot("\(name)-\(n)-line"); clear("toast.bubble", what) }
            // while the page turns; and all through a level the tab stays where it is
            let place = tab.frame
            func still(_ when: String) {
                clear("walk.tab", "\(what), \(when)")
                XCTAssertEqual(tab.frame, place, "\(what), \(when): it stays")
            }
            still("walked")
            if n == 73 {   // the trifold, with its other crease in hand: the book is laid out anew
                app.buttons["crease"].tap(); Thread.sleep(forTimeInterval: 0.8)
                XCTAssertEqual(f.probe("face"), "2", "\(what): the third page's crease")
                still("the third page's crease")
                shot("\(name)-\(n)-crease")
                for k in 1...3 { app.buttons["fold.more"].tap(); Thread.sleep(forTimeInterval: 0.6); still("third page turned \(k)") }
                app.buttons["fold.open"].tap(); Thread.sleep(forTimeInterval: 1)
                app.buttons["crease"].tap(); Thread.sleep(forTimeInterval: 0.8)
                XCTAssertEqual(f.probe("face"), "0", "\(what): the book's crease again")
            }
            for k in 1...6 where app.buttons["fold.more"].isEnabled {
                app.buttons["fold.more"].tap()
                Thread.sleep(forTimeInterval: 0.6)
                still("turned \(k)")
            }
            app.terminate()
        }
    }

    private static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    func testPhone() { check("phone", []) }
    func testLargestText() { check("text", Self.largest) }
    func testLargeSquares() { check("squares", ["-largeGrid", "YES"]) }
    func testLargeSquaresAndText() { check("both", ["-largeGrid", "YES"] + Self.largest) }
    func testInnerDisplay() { check("inner", ["-duoInnerSim", "YES"]) }

    /// The inner display at its real size (-stage): the ribbon hangs at the edge, off the squares at every fold, and its panel walks.
    func testTheRibbonOnTheWideInnerDisplay() {
        launch(43, ["-stage", "951x669", "-levelMap", "S.......|......G."])
        let tab = app.buttons["walk.tab"], place = tab.frame
        XCTAssertGreaterThan(place.height, place.width * 3, "the ribbon, not the short tab: \(place)")
        XCTAssertEqual(place.maxX, app.frame.maxX, accuracy: 1, "on the window's edge")
        clear("walk.tab", "flat"); shot("wide-2-rows")
        for k in 1...8 where app.buttons["fold.more"].isEnabled {
            app.buttons["fold.more"].tap(); Thread.sleep(forTimeInterval: 0.6)
            clear("walk.tab", "turned \(k)"); XCTAssertEqual(tab.frame, place, "turned \(k): it stays")
        }
        app.buttons["fold.open"].tap(); Thread.sleep(forTimeInterval: 1)
        let me = f.probe("me"), finger = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: place.midX, dy: place.midY))
        finger.tap()
        XCTAssertTrue(app.buttons["step.right"].waitForExistence(timeout: 2), "the panel opens")
        shot("wide-panel")
        app.buttons["step.right"].tap(); Thread.sleep(forTimeInterval: 0.7)
        finger.tap(); XCTAssertTrue(app.buttons["step.right"].waitForNonExistence(timeout: 2), "and shuts")
        XCTAssertNotEqual(f.probe("me"), me, "a step from the panel")
        app.terminate()
        // the trifold's third page swings out over the edge: no room, the short tab
        launch(73, ["-stage", "951x669"])
        shortTab("the trifold", scale: app.frame.width / 951); clear("walk.tab", "the trifold"); shot("wide-trifold")
    }

    /// The longest thing a level says (her death on glue), in every language: all of it on screen, over no square, shut and laid flat again.
    func testTheLongestLineIsAllThere() {
        for (lang, locale, whole) in [("zh-Hans", "zh_CN", "整关重来"), ("en", "en_US", "The level starts over."), ("ja", "ja_JP", "このステージは最初から"), ("ko", "ko_KR", "처음부터 다시 해요")] {
            for (name, extra) in [("phone", []), ("text", Self.largest), ("squares", ["-largeGrid", "YES"]), ("inner", ["-duoInnerSim", "YES"])] as [(String, [String])] {
                launch(15, ["-levelMap", "Gg....x.|...S....|........|........|........", "-levelReply", "YES"] + extra, (lang, locale))
                app.descendants(matching: .any)["tile-2-1"].firstMatch.tap()
                Thread.sleep(forTimeInterval: 0.8)
                app.buttons["fold.close"].tap()
                let what = "\(lang) \(name)", bubble = app.descendants(matching: .any).matching(identifier: "toast.bubble").firstMatch
                XCTAssertTrue(bubble.waitForExistence(timeout: 4), what)
                XCTAssertTrue(f.probe("toast").contains(whole), "\(what): \(f.probe("toast"))")
                let end = Date().addingTimeInterval(3)
                while f.probe("loss") == "1", Date() < end { usleep(80_000) }
                Thread.sleep(forTimeInterval: 0.3)
                XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(bubble.frame), "\(what): \(bubble.frame)")
                shot("long-\(lang)-\(name)")
                clear("toast.bubble", what)
                app.terminate()
            }
        }
    }

    /// The short tab in the top bar opens the same panel.
    func testTheShortTabOpensThePanel() {
        launch(99, ["-largeGrid", "YES"])
        app.buttons["walk.tab"].tap()
        XCTAssertTrue(app.buttons["step.up"].waitForExistence(timeout: 2))
        shot("panel")
    }

    /// Delivered, the short tab goes, and nothing in the top bar moves into its place. Drawn in high contrast, for the shots.
    func testTheTitleStaysWhenTheTabGoes() {
        launch(43, ["-highContrast", "YES"]); shot("hc-two-rows"); app.terminate()
        launch(15, ["-levelMap", "SG......|........|........|........|........", "-highContrast", "YES"])
        let name = app.descendants(matching: .any)["level.name"].firstMatch, tab = app.buttons["walk.tab"]
        shortTab("five rows")
        shot("hc-tab")
        let before = name.frame
        app.descendants(matching: .any)["tile-1-0"].firstMatch.tap()
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8))
        XCTAssertTrue(tab.waitForNonExistence(timeout: 2), "gone")
        XCTAssertEqual(name.frame, before, "the title has not moved")
        shot("hc-won")
    }

    /// Beside the short tab a long name and line (15-1 has the longest of the English and Japanese ones) run on over two lines: inside
    /// the bar, clear of the tab and of 「书」, one element with the label it has without the tab; and won, it all stays.
    func testALongTitleBesideTheShortTab() {
        let board = ["-levelMap", "SG......|........|........|........"], xl = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]
        for (lang, extra, tag) in [(("en", "en_US"), [], "en"), (("ja", "ja_JP"), [], "ja"), (("ja", "ja_JP"), xl, "ja-xl")] as [((String, String), [String], String)] {
            launch(87, board + extra, lang)
            let names = app.descendants(matching: .any).matching(identifier: "level.name"), tab = app.buttons["walk.tab"].frame, hint = app.buttons["hint"].frame
            XCTAssertEqual(names.count, 1, tag)
            let name = names.firstMatch, before = name.frame, label = name.label
            shot("title-\(tag)")
            XCTAssertGreaterThan(before.height, 22, "\(tag): two lines")
            XCTAssertGreaterThanOrEqual(before.minY, hint.midY - 24.5, "\(tag): in the bar"); XCTAssertLessThanOrEqual(before.maxY, hint.midY + 24.5, "\(tag): in the bar")
            XCTAssertLessThanOrEqual(before.maxX, tab.minX, tag); XCTAssertGreaterThanOrEqual(before.minX, app.buttons["nav.book"].frame.maxX, tag)
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), tag)
            XCTAssertEqual(name.frame, before, "\(tag): won, the title has not moved")
            app.terminate()
            app.launchArguments = app.launchArguments.map { $0 == "-buttonControl" ? "-noButtons" : $0 }
            app.launch()
            XCTAssertTrue(name.waitForExistence(timeout: 8), tag)
            XCTAssertEqual(name.label, label, "\(tag): read as it is without the tab")
            app.terminate()
        }
    }

    /// The same two lines for everybody, without button control: between 「书」 and 「重新开始」, inside the bar, and neither a step nor
    /// the win moves them. 5-2 in English (cut before, whole now), 12-4 on the trifold, the longest that fit in Japanese and Chinese.
    func testALongTitleWithoutTheButtons() {
        let page = "S.G.....|........|........|........", three = "S.G.........|............|............"
        for (n, board, lang, tag) in [(27, page, ("en", "en_US"), "en"), (76, three, ("en", "en_US"), "en-trifold"),
                                      (90, page, ("ja", "ja_JP"), "ja"), (87, page, ("zh-Hans", "zh_CN"), "zh")] {
            app = XCUIApplication()
            app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "\(n)", "-levelMap", board,
                                   "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1]
            app.launch(); f = FoldDriver(app: app)
            let names = app.descendants(matching: .any).matching(identifier: "level.name"), name = names.firstMatch, restart = app.buttons["restart"].firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 8), tag); Thread.sleep(forTimeInterval: 1.2)
            XCTAssertEqual(names.count, 1, tag); XCTAssertFalse(app.buttons["walk.tab"].exists, tag)
            let before = name.frame, hint = app.buttons["hint"].frame
            shot("plain-\(tag)")
            XCTAssertGreaterThan(before.height, 22, "\(tag): two lines")
            XCTAssertGreaterThanOrEqual(before.minY, hint.midY - 24.5, "\(tag): in the bar"); XCTAssertLessThanOrEqual(before.maxY, hint.midY + 24.5, "\(tag): in the bar")
            XCTAssertLessThanOrEqual(before.maxX, restart.frame.minX, tag); XCTAssertGreaterThanOrEqual(before.minX, app.buttons["nav.book"].frame.maxX, tag)
            let me = f.probe("me")
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertNotEqual(f.probe("me"), me, "\(tag): a step")
            XCTAssertEqual(name.frame, before, "\(tag): a step, the title has not moved")
            app.descendants(matching: .any)["tile-2-0"].firstMatch.tap()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), tag)
            XCTAssertEqual(name.frame, before, "\(tag): won, the title has not moved")
            app.terminate()
        }
    }
}
