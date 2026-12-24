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
        app.launchQuietly()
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
        XCTAssertGreaterThanOrEqual(min(tab.width, tab.height), 44 * scale - 0.2, "\(what): \(tab)")
        XCTAssertFalse(tab.insetBy(dx: 0.01, dy: 0.01).intersects(hint), "\(what): \(tab) and \(hint)")
    }

    /// Where to tap square `s`: by its outer edge, halfway down; if 「↓ N」 lies over that, on the same square above the mark or left of it.
    func offTheMark(_ s: CGRect, _ what: String) -> CGVector {
        XCTAssertTrue(app.buttons["grid.more"].waitForNonExistence(timeout: 8), "\(what): the sentence folds into the mark")
        let mark = app.buttons["grid.moreMark"], at = CGPoint(x: s.maxX - 5, y: s.midY)
        guard mark.exists, case let m = mark.frame.insetBy(dx: -6, dy: -6), m.contains(at) else { return CGVector(dx: at.x, dy: at.y) }
        if m.minY > s.minY + 6 { return CGVector(dx: at.x, dy: m.minY) }
        XCTAssertGreaterThan(m.minX, s.minX + 6, "\(what): a part of \(s) that \(mark.frame) leaves free")
        return CGVector(dx: m.minX, dy: at.y)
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
            app.coordinate(withNormalizedOffset: .zero).withOffset(offTheMark(right.1, what)).tap()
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

    /// The stage is as wide as the window's safe area lets it be: its scale and its right edge, from 「书」 and 「?」, 8 pt inside its edges.
    func stage() -> (scale: Double, right: Double) {
        let l = app.buttons["nav.book"].frame.minX, r = app.buttons["hint"].frame.maxX, k = (r - l) / (951 - 16)
        return (k, r + 8 * k)
    }

    /// The inner display at its real size (-stage): the ribbon hangs at the edge, off the squares at every fold, and its panel walks.
    func testTheRibbonOnTheWideInnerDisplay() {
        launch(43, ["-stage", "951x669", "-levelMap", "S.......|......G."])
        let tab = app.buttons["walk.tab"], place = tab.frame
        XCTAssertGreaterThan(place.height, place.width * 3, "the ribbon, not the short tab: \(place)")
        XCTAssertEqual(place.maxX, stage().right, accuracy: 1, "on the window's edge")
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
        app.buttons["walk.close"].tap(); XCTAssertTrue(app.buttons["step.right"].waitForNonExistence(timeout: 2), "and shuts")
        XCTAssertNotEqual(f.probe("me"), me, "a step from the panel"); XCTAssertEqual(tab.frame, place, "the ribbon is back")
        app.terminate()
        // the trifold's third page swings out over the edge: no room, the short tab
        launch(73, ["-stage", "951x669"])
        shortTab("the trifold", scale: stage().scale); clear("walk.tab", "the trifold"); shot("wide-trifold")
    }

    /// What the open panel tells of the book behind it (the panel is modal): where it is drawn, its angle, whether a death is on screen.
    func behind() -> (book: CGRect, angle: Int, loss: Bool)? {
        let v = (app.descendants(matching: .any)["probe.panel"].firstMatch.value as? String ?? "").split(separator: " ").compactMap { Double($0) }
        return v.count == 6 ? (CGRect(x: v[0], y: v[1], width: v[2] - v[0], height: v[3] - v[1]), Int(v[4]), v[5] == 1) : nil
    }
    func at(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)) }
    func openPanel(_ tab: CGRect, _ what: String) {
        at(tab.midX, tab.midY).tap()
        XCTAssertTrue(app.buttons["walk.close"].waitForExistence(timeout: 2), "\(what): it opens"); Thread.sleep(forTimeInterval: 0.6)
    }
    func shutPanel(_ what: String) {
        app.buttons["walk.close"].tap()
        XCTAssertTrue(app.buttons["walk.close"].waitForNonExistence(timeout: 2), "\(what): it shuts"); Thread.sleep(forTimeInterval: 0.6)
    }
    var bookX: Double { Double(f.probe("bookX")) ?? -1 }
    /// The real inner display's window, the walker in the first corner and the goal in the last.
    func wide(_ n: Int, _ rows: Int, columns: Int = 8, _ extra: [String] = [], _ lang: (String, String) = ("zh-Hans", "zh_CN")) {
        let empty = String(repeating: ".", count: columns)
        launch(n, ["-stage", "951x669", "-levelMap", (["S" + empty.dropFirst(2) + "G"] + Array(repeating: empty, count: rows - 1)).joined(separator: "|")] + extra, lang)
    }

    /// On the inner display the open panel keeps off the book, which steps aside for it (two pages: to the left; the trifold leaves room on
    /// its left as it is), flat and while the page leans. While it is open a square takes a tap where it is now, and a finger turns the
    /// page; shut, the book is back.
    func testThePanelStandsBesideTheBook() {
        for (n, rows, left, tag) in [(43, 2, false, "2-rows"), (32, 6, false, "6-rows"), (73, 3, true, "trifold")] {
            wide(n, rows, columns: left ? 12 : 8)
            let k = stage().scale, home = bookX, tab = app.buttons["walk.tab"].frame
            let next = app.descendants(matching: .any)["tile-1-0"].firstMatch.frame, start = f.probe("me")
            openPanel(tab, tag); shot("panel-\(tag)")
            let panel = app.descendants(matching: .any)["walk.panel"].firstMatch.frame
            guard let now = behind()?.book else { XCTFail("\(tag): no probe.panel"); continue }
            XCTAssertEqual(panel.width, 200 * k, accuracy: 1, tag); XCTAssertEqual(panel.midY, now.midY, accuracy: 2, "\(tag): beside the middle of the board")
            XCTAssertFalse(panel.intersects(now), "\(tag): \(panel) over the book \(now)")
            XCTAssertEqual(panel.midX < now.midX, left, "\(tag): its side")
            if left { XCTAssertEqual(now.minX, home, accuracy: 1, tag) } else { XCTAssertLessThan(now.minX, home - 80 * k, "\(tag): the book has stepped aside") }
            // a square, where it is now
            at(next.midX + now.minX - home, next.midY).tap(); Thread.sleep(forTimeInterval: 0.8)
            shutPanel(tag)
            XCTAssertEqual(f.probe("me"), "1,0", "\(tag): one step to the square touched, from \(start)")
            XCTAssertEqual(bookX, home, accuracy: 0.5, "\(tag): the book is back")
            // the page turning: the squares come towards the eye, and so wider, the widest just off flat; as far as the book steps aside,
            // they keep off the panel. (On the trifold only what has a frame to read: the third page's edge has none as it swings over.)
            for (turned, to) in [("fold.more", 165), ("fold.lean", 45), ("fold.more", 30)] {
                app.buttons[turned].tap(); Thread.sleep(forTimeInterval: 1)
                let angle = f.phys(), tiles = squares()
                XCTAssertEqual(angle, to, "\(tag), \(turned)"); XCTAssertFalse(tiles.isEmpty, tag)
                openPanel(tab, "\(tag), \(turned)"); shot("panel-\(tag)-\(angle)")
                XCTAssertEqual(behind()?.angle, angle, "\(tag): the page stays at its angle")
                let there = app.descendants(matching: .any)["walk.panel"].firstMatch.frame
                for (id, s) in tiles where s.offsetBy(dx: now.minX - home, dy: 0).insetBy(dx: 0.5, dy: 0.5).intersects(there) { XCTFail("\(tag), \(angle)°: the panel \(there) is over \(id) \(s)") }
                shutPanel(tag)
                XCTAssertEqual(f.phys(), angle, "\(tag): and when the panel shuts"); XCTAssertEqual(bookX, home, accuracy: 0.5, tag)
            }
            app.buttons["fold.open"].tap(); Thread.sleep(forTimeInterval: 1)
            // the page, from its middle over to the other side
            openPanel(tab, tag)
            let y = now.midY, reach = now.width / (left ? 6 : 4), crease = now.minX + now.width / (left ? 3 : 2)
            at(crease + reach, y).press(forDuration: 0.08, thenDragTo: at(crease - reach * 1.1, y), withVelocity: 300, thenHoldForDuration: 0.3)
            Thread.sleep(forTimeInterval: 1); shot("panel-\(tag)-shut")
            shutPanel(tag)
            XCTAssertEqual(f.phys(), 0, "\(tag): the page is shut"); XCTAssertEqual(app.buttons["walk.tab"].frame, tab, "\(tag): 「走」 is where it was")
            app.terminate()
        }
    }

    /// The panel shut again while the book is still on its way: the book comes back. A page a finger left halfway keeps its angle as the
    /// panel opens and shuts.
    func testThePanelOpenedAndShutInAHurry() {
        wide(43, 2)
        let home = bookX, tab = app.buttons["walk.tab"].frame, right = stage().right, k = stage().scale
        openPanel(tab, "first"); let cross = app.buttons["walk.close"].frame; shutPanel("first")
        for _ in 0..<3 { at(tab.midX, tab.midY).tap(); at(cross.midX, cross.midY).tap() }
        Thread.sleep(forTimeInterval: 1)
        if app.buttons["walk.close"].exists { shutPanel("the last tap came before the panel") }
        XCTAssertEqual(bookX, home, accuracy: 0.5, "the book is back"); XCTAssertEqual(tab, app.buttons["walk.tab"].frame)
        XCTAssertEqual(f.probe("me"), "0,0", "no tap went to the board")
        // a finger leaves the page partway
        let tile = app.descendants(matching: .any)["tile-6-0"].firstMatch.frame
        at(tile.midX, tile.maxY).press(forDuration: 0.08, thenDragTo: at(tile.midX - 300 * k, tile.maxY), withVelocity: 150, thenHoldForDuration: 0.5)
        Thread.sleep(forTimeInterval: 1)
        let angle = f.phys(); XCTAssertTrue((1..<180).contains(angle), "partway: \(angle)°, in a window up to \(right)")
        openPanel(tab, "partway"); shot("panel-partway")
        XCTAssertEqual(behind()?.angle, angle, "opened"); XCTAssertLessThan(behind()?.book.minX ?? 999, home - 80 * k, "aside")
        shutPanel("partway")
        XCTAssertEqual(f.phys(), angle, "shut"); XCTAssertEqual(bookX, home, accuracy: 0.5)
    }

    /// Delivered with the panel open, the next level begins without it, its book in the middle: on the inner display and on the phone.
    func testTheNextLevelBeginsWithoutThePanel() {
        for (what, extra) in [("inner", ["-stage", "951x669"]), ("phone", [])] {
            launch(43, extra + ["-levelMap", "SG......|........"])
            openPanel(app.buttons["walk.tab"].frame, what)
            app.buttons[what == "inner" ? "step.right" : "step.up"].tap()   // upright, the columns go up the screen
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "\(what): delivered"); XCTAssertFalse(app.buttons["walk.close"].exists, what)
            app.buttons["win.next"].tap()
            XCTAssertTrue(app.buttons["walk.tab"].waitForExistence(timeout: 8), "\(what): the next level"); Thread.sleep(forTimeInterval: 1.5)
            XCTAssertFalse(app.buttons["walk.close"].exists, "\(what): no panel")
            if what == "inner" {
                let edge = stage(), first = app.descendants(matching: .any)["tile-0-0"].firstMatch.frame, last = app.descendants(matching: .any)["tile-7-0"].firstMatch.frame
                XCTAssertEqual((first.minX + last.maxX) / 2, edge.right - 951 / 2 * edge.scale, accuracy: 1.5, "the book is in the middle"); shot("panel-next")
            }
            app.terminate()
        }
    }

    /// A death with the panel open: the page goes back, the panel stays, the book stays aside; shut, all is as at the start.
    func testADeathBesideThePanel() {
        launch(15, ["-stage", "951x669", "-levelMap", "Gg....x.|...S....|........|........|........", "-levelReply", "YES"])
        let home = bookX, tab = app.buttons["walk.tab"].frame, close = app.buttons["fold.close"].frame, k = stage().scale
        app.descendants(matching: .any)["tile-2-1"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
        openPanel(tab, "before")
        at(close.midX, close.midY).tap()
        var died = false; let end = Date().addingTimeInterval(8)
        while Date() < end { let b = behind(); if b?.loss == true { died = true } else if died, b != nil { break }; usleep(60_000) }
        XCTAssertTrue(died, "she dies, and the panel is there to tell"); Thread.sleep(forTimeInterval: 1); shot("panel-death")
        XCTAssertEqual(behind()?.loss, false, "it is over"); XCTAssertEqual(behind()?.angle, 180, "the page is back, laid flat")
        XCTAssertLessThan(behind()?.book.minX ?? 999, home - 40 * k, "still aside")
        shutPanel("after")
        XCTAssertEqual(f.probe("me"), "3,1", "at the start"); XCTAssertEqual(bookX, home, accuracy: 0.5, "the book is back")
    }

    /// At the largest text the panel is as tall as it gets, and the title above takes the most room: it still fits between the two.
    func testThePanelFitsAtTheLargestText() {
        for (n, lang) in [(87, ("zh-Hans", "zh_CN")), (87, ("en", "en_US")), (87, ("ko", "ko_KR"))] {   // 15-1, the longest line up to chapter 17
            launch(n, ["-stage", "951x669"] + Self.largest, lang)
            openPanel(app.buttons["walk.tab"].frame, lang.0); shot("panel-text-\(lang.0)")
            let panel = app.descendants(matching: .any)["walk.panel"].firstMatch.frame; shutPanel(lang.0)
            let title = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '15-1 · '")).firstMatch.frame.maxY
            XCTAssertGreaterThan(title, 0, lang.0)
            XCTAssertGreaterThanOrEqual(panel.minY, title - 0.5, "\(lang.0): under the title"); XCTAssertLessThanOrEqual(panel.maxY, app.buttons["fold.more"].frame.minY, "\(lang.0): over the footer")
            app.terminate()
        }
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
                guard bubble.exists, case let line = bubble.frame, let told = bubble.value as? String else { XCTFail("\(what): gone too soon"); app.terminate(); continue }
                XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(line), "\(what): \(line)")
                shot("long-\(lang)-\(name)")
                for t in squares() { XCTAssertFalse(t.1.insetBy(dx: 1, dy: 1).intersects(line), "\(what): \(told) on \(t.0)") }
                // over the buttons only where there is no room between them (it lets taps through)
                for id in ["nav.book", "restart", "walk.tab", "hint"] where app.buttons[id].exists && !told.hasPrefix("across") {
                    XCTAssertFalse(line.insetBy(dx: 0.5, dy: 0.5).intersects(app.buttons[id].frame), "\(what): \(line) on \(id)")
                }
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
        let board = ["-levelMap", "S.G.....|........|........|........"], xl = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]
        for (lang, extra, tag) in [(("en", "en_US"), [], "en"), (("ja", "ja_JP"), [], "ja"), (("ja", "ja_JP"), xl, "ja-xl")] as [((String, String), [String], String)] {
            launch(87, board + extra, lang)
            let names = app.descendants(matching: .any).matching(identifier: "level.name"), tab = app.buttons["walk.tab"].frame, hint = app.buttons["hint"].frame
            XCTAssertEqual(names.count, 1, tag)
            let name = names.firstMatch, before = name.frame, label = name.label
            shot("title-\(tag)")
            let d = drawn(); XCTAssertEqual(d.lines, tag == "ja-xl" ? 3 : 2, tag); XCTAssertTrue(d.whole, "\(tag): not cut")
            XCTAssertGreaterThanOrEqual(before.minY, hint.midY - 24.5, "\(tag): in the bar"); XCTAssertLessThanOrEqual(before.maxY, hint.midY + 24.5, "\(tag): in the bar")
            XCTAssertLessThanOrEqual(before.maxX, tab.minX, tag); XCTAssertGreaterThanOrEqual(before.minX, app.buttons["nav.book"].frame.maxX, tag)
            let start = f.probe("me")
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertNotEqual(f.probe("me"), start, "\(tag): a step"); XCTAssertEqual(name.frame, before, "\(tag): a step")
            app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertEqual(f.probe("me"), start, "\(tag): undone"); XCTAssertEqual(name.frame, before, "\(tag): the undo")
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
            app.descendants(matching: .any)["tile-2-0"].firstMatch.tap()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), tag)
            XCTAssertEqual(name.frame, before, "\(tag): won")
            app.terminate()
            app.launchArguments = app.launchArguments.map { $0 == "-buttonControl" ? "-noButtons" : $0 }
            app.launch()
            XCTAssertTrue(name.waitForExistence(timeout: 8), tag)
            XCTAssertEqual(name.label, label, "\(tag): read as it is without the tab")
            app.terminate()
        }
    }

    /// A level as most people have it, without button control.
    func launchPlain(_ n: Int, _ lang: (String, String), _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "\(n)",
                               "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1] + extra
        app.launch(); f = FoldDriver(app: app)
        XCTAssertTrue(title.waitForExistence(timeout: 8), "\(n)"); Thread.sleep(forTimeInterval: 1.2)
        XCTAssertFalse(app.buttons["walk.tab"].exists, "\(n)")
    }
    var title: XCUIElement { app.descendants(matching: .any)["level.name"].firstMatch }
    /// As SwiftUI has set it (`probe.title`): whole or cut, its lines, the height of its letters. A frame's height does not tell one line
    /// from two shrunk ones, and the label is whole however much of it is drawn.
    func drawn() -> (whole: Bool, lines: Int, ascent: Double) {
        let v = (app.descendants(matching: .any)["probe.title"].firstMatch.value as? String ?? "").split(separator: ";").map(String.init)
        guard v.count == 3 else { XCTFail("probe.title: \(v)"); return (false, 0, 0) }
        return (v[0] == "whole", Int(v[1].dropFirst(6)) ?? 0, Double(v[2].dropFirst(7)) ?? 0)
    }

    /// Two lines for everybody, without button control: all of the text, inside the bar, between 「书」 and 「重新开始」; and no step, no
    /// restart and no win moves it. A title that does not fit beside the gap on the left (15-4 in English; 5-2 on a 375 pt phone)
    /// takes the gap too. Which ones keep the gap (`gap`) holds for a phone 402 pt wide only.
    func testALongTitleWithoutTheButtons() {
        let page = "S.G.....|........|........|........", three = "S.G.........|............|............", small = ["-stage", "375x667"]
        for (n, board, lang, extra, gap, tag) in [
            (27, page, ("en", "en_US"), [], true, "en"), (76, three, ("en", "en_US"), [], false, "en-trifold"), (90, page, ("en", "en_US"), [], false, "en-no-gap"),
            (27, page, ("en", "en_US"), small, false, "en-375"), (90, page, ("ja", "ja_JP"), [], false, "ja"), (87, page, ("zh-Hans", "zh_CN"), [], true, "zh"),
        ] as [(Int, String, (String, String), [String], Bool, String)] {
            launchPlain(n, lang, ["-levelMap", board] + extra)
            XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "level.name").count, 1, tag)
            let before = title.frame, hint = app.buttons["hint"].frame, restart = app.buttons["restart"].firstMatch, book = app.buttons["nav.book"].frame
            shot("plain-\(tag)")
            let d = drawn(); XCTAssertTrue(d.whole, "\(tag): not cut"); XCTAssertEqual(d.lines, 2, tag)
            XCTAssertGreaterThanOrEqual(before.minY, hint.midY - 24.5, "\(tag): in the bar"); XCTAssertLessThanOrEqual(before.maxY, hint.midY + 24.5, "\(tag): in the bar")
            XCTAssertLessThanOrEqual(before.maxX, restart.frame.minX, tag); XCTAssertGreaterThanOrEqual(before.minX, book.maxX, tag)
            XCTAssertEqual(before.minX > book.maxX + 48, gap, "\(tag): the gap on the left, \(before)")
            let start = f.probe("me")
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertNotEqual(f.probe("me"), start, "\(tag): a step"); XCTAssertEqual(title.frame, before, "\(tag): a step")
            restart.tap(); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertEqual(f.probe("me"), start, "\(tag): back"); XCTAssertEqual(title.frame, before, "\(tag): the restart")
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap(); Thread.sleep(forTimeInterval: 0.8)
            app.descendants(matching: .any)["tile-2-0"].firstMatch.tap()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), tag)
            XCTAssertEqual(title.frame, before, "\(tag): won")
            app.terminate()
        }
    }

    /// Where two lines would have to be too small there are three, still inside the bar's 48 pt, whole and in one place as the level goes on.
    func testAVeryLongTitleTakesThreeLines() {
        for (n, lang, small, buttons, tag) in [(115, ("en", "en_US"), true, false, "en-375"), (112, ("ko", "ko_KR"), false, false, "ko"), (114, ("ja", "ja_JP"), true, true, "ja-375-buttons"), (116, ("en", "en_US"), true, true, "en-375-buttons"),
                                               (116, ("en", "en_US"), true, true, "en-320"), (114, ("ko", "ko_KR"), true, true, "ko-320")] as [(Int, (String, String), Bool, Bool, String)] {
            let size = small ? ["-stage", tag.hasSuffix("320") ? "320x568" : "375x667"] : []
            if buttons { launch(n, size, lang) } else { launchPlain(n, lang, size) }
            let before = title.frame, hint = app.buttons["hint"].frame, d = drawn(); shot("three-\(tag)")
            XCTAssertTrue(d.whole, "\(tag): not cut"); XCTAssertEqual(d.lines, 3, tag)
            XCTAssertGreaterThanOrEqual(before.minY, hint.midY - 24.5, "\(tag): in the bar"); XCTAssertLessThanOrEqual(before.maxY, hint.midY + 24.5, "\(tag): in the bar")
            XCTAssertGreaterThanOrEqual(before.minX, app.buttons["nav.book"].frame.maxX, tag)
            let next = app.buttons[buttons ? "walk.tab" : "restart"].firstMatch.frame.minX
            XCTAssertLessThanOrEqual(before.maxX, next, tag)
            app.buttons["hint"].tap(); Thread.sleep(forTimeInterval: 1); XCTAssertEqual(title.frame, before, "\(tag): it stays")
            app.terminate()
        }
    }

    /// The title under the bar at the largest text: whole, in no more than half of the room it shares with the board; short, it is as
    /// large as asked for, long, a step or more smaller, and then a long press shows it large and leaves the board alone.
    func testTheLargeTitleIsWhole() {
        let large = app(at: "L"), low = ["-stage", "375x647"]
        func block() -> XCUIElement { app.descendants(matching: .any)["level.title"].firstMatch }
        // the sizes TitleFitTests works with, against 28 pt at the default text size
        for (lang, ax5, xxxl) in [(("zh-Hans", "zh_CN"), 56.0, 33.8), (("en", "en_US"), 58, 34)] {
            launch(45, large + ["-largeGrid", "YES"], lang); let plain = drawn().ascent; app.terminate()
            launch(45, app(at: "XXXL") + ["-largeGrid", "YES"], lang); XCTAssertEqual(drawn().ascent / plain, xxxl / 28, accuracy: 0.03, lang.0); app.terminate()
            launch(45, Self.largest, lang); XCTAssertEqual(drawn().ascent / plain, ax5 / 28, accuracy: 0.03, "\(lang.0): the full size"); app.terminate()
        }
        for (n, lang, extra, buttons, tag) in [(87, ("ko", "ko_KR"), low, true, "15-1-ko-low"), (112, ("ko", "ko_KR"), low, true, "19-6-ko-low"), (112, ("ko", "ko_KR"), low, false, "19-6-ko-low-plain"), (112, ("ko", "ko_KR"), [], true, "19-6-ko"),
                                               (112, ("ja", "ja_JP"), low, true, "19-6-ja-low"), (115, ("en", "en_US"), low, true, "20-2-en-low"), (73, ("en", "en_US"), low, false, "12-1-en-low")] as [(Int, (String, String), [String], Bool, String)] {
            if buttons { launch(n, Self.largest + extra, lang) } else { launchLarge(n, lang, Self.largest + extra) }
            shot("large-\(tag)")
            let d = drawn(), t = block().frame, bar = app.buttons["hint"].frame.midY + 24
            XCTAssertTrue(d.whole, "\(tag): not cut")
            // the room: from the bar to the footer, or to 「第三页」, or to the bottom
            let foot = app.buttons[buttons ? "fold.more" : "crease"].firstMatch, bottom = extra.isEmpty ? foot.frame.minY - 6 : foot.exists ? foot.frame.minY - (buttons ? 6 : 0) : bar + 647 - 48 - 6
            XCTAssertLessThanOrEqual(t.height, (bottom - bar) / 2 + 1, "\(tag): \(t) of \(bar) to \(bottom)")
            if !extra.isEmpty { XCTAssertLessThanOrEqual(bar - 48 + 647 - bottom, buttons ? 92 : foot.exists ? 84 : 6, "\(tag): the footer TitleFitTests reckons with") }
            print("LARGE \(tag): ascent \(d.ascent), title \(Int(t.height)), room \(Int(bottom - bar)), footer \(Int(bar - 48 + 647 - bottom))")
            if tag == "19-6-ko-low" {
                let me = f.probe("me"), angle = f.phys()
                DispatchQueue.global().asyncAfter(deadline: .now() + 1.6) { self.shot("large-pressed") }
                block().press(forDuration: 2.5); Thread.sleep(forTimeInterval: 0.6)
                XCTAssertEqual(f.probe("me"), me); XCTAssertEqual(f.phys(), angle, "the press is not the board's")
            }
            app.terminate()
        }
    }
    func app(at size: String) -> [String] { ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"] }
    /// launchPlain, where the title is under the bar.
    func launchLarge(_ n: Int, _ lang: (String, String), _ extra: [String]) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "\(n)", "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1] + extra
        app.launch(); f = FoldDriver(app: app)
        XCTAssertTrue(app.descendants(matching: .any)["level.title"].firstMatch.waitForExistence(timeout: 8), "\(n)"); Thread.sleep(forTimeInterval: 1.2)
    }

    /// The probe does say "cut" where there is no room at all: a small window, the longest line.
    func testTheProbeSeesACutTitle() {
        launchPlain(87, ("en", "en_US"), ["-stage", "220x568"])
        XCTAssertFalse(drawn().whole)
    }

    /// A short title is one line at full size; and 1-4, on one line beside the short tab, on two without it, is read the same.
    func testAShortTitleIsOneLine() {
        launchPlain(45, ("zh-Hans", "zh_CN"))
        var d = drawn(); XCTAssertEqual(d.lines, 1); XCTAssertTrue(d.whole); shot("plain-one-line"); app.terminate()
        for lang in [("zh-Hans", "zh_CN"), ("en", "en_US"), ("ja", "ja_JP")] {
            launch(4, [], lang); d = drawn(); XCTAssertEqual(d.lines, 1, "\(lang.0), beside the tab"); XCTAssertTrue(d.whole)
            let label = title.label, tall = d.ascent; app.terminate()
            launchPlain(4, lang); d = drawn(); XCTAssertEqual(d.lines, 2, "\(lang.0), without it"); XCTAssertTrue(d.whole)
            XCTAssertLessThan(d.ascent, tall, "\(lang.0): 15 pt, not 17")
            XCTAssertEqual(title.label, label, lang.0); app.terminate()
        }
    }

    /// The two lines follow the text size, down and up to `.xLarge` (12, 15 and about 16.7 pt).
    func testTheTwoLinesFollowTheTextSize() {
        for lang in [("en", "en_US"), ("ja", "ja_JP"), ("zh-Hans", "zh_CN")] {
            var a: [Double] = []
            for size in ["XS", "L", "XL"] {
                launchPlain(1, lang, ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
                let d = drawn(); XCTAssertTrue(d.whole, "\(lang.0) \(size)"); XCTAssertEqual(d.lines, 2, "\(lang.0) \(size)")
                XCTAssertLessThanOrEqual(title.frame.height, 48, "\(lang.0) \(size)")
                a.append(d.ascent); app.terminate()
            }
            XCTAssertEqual(a[0] / a[1], 12.0 / 15, accuracy: 0.04, "\(lang.0): \(a)")
            // 1.11; less in Japanese, whose two lines come to about 48 pt and may shrink a little to stay inside. 1 is not grown at all
            XCTAssertGreaterThan(a[2] / a[1], 1.04, "\(lang.0): \(a)"); XCTAssertLessThan(a[2] / a[1], 1.16, "\(lang.0): \(a)")
        }
    }
}
