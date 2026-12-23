import XCTest

/// What is said at the foot of the screen: 「下页还有 N 行」 and its small mark, the words of the button footer, the slips' text at the
/// largest size; and the rule line, which keeps to the free paper. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class NoticesUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    static let langs = [("zh-Hans", "zh_CN"), ("en", "en_US"), ("ja", "ja_JP"), ("ko", "ko_KR")]
    /// Extra-large squares, eight of them down the screen under a title of three lines (19-6): they run on below it. At the top one is a step from the other.
    static let tall = ["-largeGrid", "YES", "-levelMap", "......GS|........|........|........"]

    override func setUp() { continueAfterFailure = true }
    func launch(_ n: Int, _ extra: [String], _ lang: (String, String) = langs[0], slips: Bool = false) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "\(n)", "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1] + (slips ? [] : ["-noSlips", "YES"]) + extra
        app.launchQuietly(); f = FoldDriver(app: app)
        XCTAssertTrue(app.buttons["nav.book"].waitForExistence(timeout: 8), "\(n)")
    }
    func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("notice-\(name).png"))
    }
    var whole: XCUIElement { app.buttons["grid.more"] }
    var mark: XCUIElement { app.buttons["grid.moreMark"] }

    /// The sentence for its time (4 s; 9 here, so that a slow machine sees it too), then the mark in the corner; a tap brings the sentence back for as long; at the last row there is neither.
    func testTheRowsBelowAreToldAndThenMarked() {
        for (tag, n, extra, still) in [("largest", 114, Self.largest + ["-buttonControl", "YES"], false), ("squares", 112, Self.tall, false), ("still", 112, Self.tall + ["-reduceMotion", "YES"], true)] as [(String, Int, [String], Bool)] {
            launch(n, extra + ["-moreFor", "9"])
            XCTAssertTrue(whole.waitForExistence(timeout: 3), "\(tag): told at once"); shot("rows-\(tag)")
            let words = whole.label; XCTAssertTrue(words.contains("两指滑动"), words); XCTAssertFalse(mark.exists, tag)
            XCTAssertTrue(app.frame.contains(whole.frame), "\(tag): \(whole.frame)")
            XCTAssertTrue(mark.waitForExistence(timeout: 14), "\(tag): then the mark"); Thread.sleep(forTimeInterval: 0.8); shot("mark-\(tag)")
            XCTAssertFalse(whole.exists, tag); XCTAssertEqual(mark.label, words, "\(tag): read as the sentence")
            XCTAssertGreaterThanOrEqual(min(mark.frame.width, mark.frame.height), 43.8, "\(tag): \(mark.frame)")
            XCTAssertEqual(mark.frame.maxX, app.frame.maxX - 12, accuracy: 1.5, tag)
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: mark.frame.midX, dy: mark.frame.midY)).tap()
            XCTAssertTrue(whole.waitForExistence(timeout: 2), "\(tag): a tap"); let back = Date()
            XCTAssertTrue(mark.waitForExistence(timeout: 14), tag); XCTAssertGreaterThan(Date().timeIntervalSince(back), 4, "\(tag): for as long")
            app.terminate()
        }
        launch(112, Self.tall + ["-bookFoot", "9", "-moreFor", "20"])
        XCTAssertTrue(whole.waitForExistence(timeout: 2)); Thread.sleep(forTimeInterval: 8)
        XCTAssertFalse(whole.exists || mark.exists, "the last row is in view"); shot("rows-foot")
    }

    /// Delivered, or under a slip, neither is there; the slip put away, the sentence begins its 4 s.
    func testTheRowsBelowGiveWay() {
        for wait in [0.5, 6] {
            launch(43, Self.tall + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL", "-moreFor", wait < 1 ? "20" : "2"]); XCTAssertTrue((wait < 1 ? whole : mark).waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 0.5)
            app.descendants(matching: .any)["tile-6-0"].firstMatch.tap()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8)); XCTAssertFalse(whole.exists || mark.exists, "delivered"); shot("rows-won-\(Int(wait))")
            app.terminate()
        }
        launch(114, Self.largest, slips: true)
        XCTAssertTrue(app.descendants(matching: .any)["slip"].waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 0.8)
        XCTAssertFalse(whole.exists || mark.exists, "under the slip"); shot("rows-slip")
        for _ in 0..<4 where app.descendants(matching: .any)["slip"].exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.6)).tap(); Thread.sleep(forTimeInterval: 0.6) }
        XCTAssertTrue(whole.waitForExistence(timeout: 3), "put away")
    }

    /// The footer: every word whole at the usual size, glyphs alone at the largest, in a plate of one height; a long press enlarges.
    func testTheFootersWords() {
        func footer() -> String { app.descendants(matching: .any)["probe.footer"].firstMatch.value as? String ?? "" }
        var tall: [CGFloat] = []
        for lang in Self.langs { for (n, row) in [(43, "ch7"), (114, "trifold")] {
            launch(n, ["-buttonControl", "YES"], lang); Thread.sleep(forTimeInterval: 0.8)
            XCTAssertEqual(footer(), "words;whole", "\(lang.0) \(row)"); shot("footer-\(lang.0)-\(row)"); tall.append(app.buttons["fold.more"].frame.minY)
            app.terminate()
        } }
        launch(114, ["-buttonControl", "YES"] + Self.largest, Self.langs[1]); Thread.sleep(forTimeInterval: 0.8)
        XCTAssertEqual(footer(), "glyphs;whole"); shot("footer-largest"); tall.append(app.buttons["fold.more"].frame.minY)
        XCTAssertEqual(tall.max()!, tall.min()!, accuracy: 0.5, "one height: \(tall)")
        for id in ["fold.more", "fold.less", "fold.lean", "fold.close", "fold.open", "crease", "undo"] { XCTAssertGreaterThanOrEqual(app.buttons[id].frame.width, 44, id); XCTAssertGreaterThan(app.buttons[id].label.count, 1, id) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.6) { self.shot("footer-pressed") }
        app.buttons["crease"].press(forDuration: 2.5)
    }

    /// At the largest text every slip shows two lines of its text at least, and lies on the screen; in English and on a small phone with the
    /// button footer too, those with the most to show.
    func testEverySlipShowsTwoLines() {
        let all = [(2, "stone"), (4, "door"), (5, "ink"), (6, "tab"), (14, "shadow"), (15, "press"), (17, "ride"), (26, "glue"), (36, "turn"), (43, "wet"), (49, "lamp"), (52, "gate"), (55, "roll"), (62, "crane"),
                   (68, "fro"), (73, "trifold"), (78, "ice"), (83, "slide"), (87, "mirror"), (92, "thaw"), (97, "reply"), (102, "ferry"), (107, "seal"), (114, "send")]
        let most = all.filter { ["stone", "roll", "crane", "fro", "trifold", "mirror", "reply", "seal", "send"].contains($0.1) }, low = ["-stage", "375x647", "-buttonControl", "YES"]
        for (tag, slips, lang, extra) in [("zh", all, Self.langs[0], []), ("en", most, Self.langs[1], []), ("zh-low", most, Self.langs[0], low), ("en-low", most, Self.langs[1], low)] as [(String, [(Int, String)], (String, String), [String])] {
            for (n, id) in slips {
                app = XCUIApplication()
                app.launchArguments = ["-noOpener", "YES", "-probe", "YES", "-slipStill", "YES", "-startLevel", "\(n)", "-fold.slipsSeen", "(\(all.map(\.1).filter { $0 != id }.joined(separator: ",")))", "-AppleLanguages", "(\(lang.0))", "-AppleLocale", lang.1] + Self.largest + extra
                app.launchQuietly(); f = FoldDriver(app: app)
                let slip = app.descendants(matching: .any)["slip"].firstMatch
                guard slip.waitForExistence(timeout: 8) else { XCTFail("\(tag) \(id): no slip on level \(n)"); app.terminate(); continue }
                Thread.sleep(forTimeInterval: 1)
                XCTAssertGreaterThanOrEqual(Int(f.probe("slipLines")) ?? 0, 2, "\(tag) \(id): lines in view")
                let bar = app.buttons["hint"].frame.midY - 24, screen = extra.isEmpty ? app.frame : CGRect(x: 0, y: bar, width: app.frame.width, height: 647)
                XCTAssertTrue(screen.insetBy(dx: -0.5, dy: -0.5).contains(slip.frame), "\(tag) \(id): \(slip.frame) in \(screen)")
                if ["send", "trifold", "roll", "seal"].contains(id) { shot("slip-\(tag)-\(id)") }
                app.terminate()
            }
        }
    }

    /// The longest thing said (she falls off with the book shut on her), on a small phone with the button footer, on trifolds, which leave the
    /// least paper: whole, inside the safe area, and off the squares unless there is no other way.
    func testTheLongestLineKeepsToTheScreen() {
        for (n, tag) in [(73, "12-1"), (114, "20-1")] { for lang in Self.langs { for (size, extra) in [("usual", []), ("largest", Self.largest)] as [(String, [String])] {
            launch(n, ["-buttonControl", "YES", "-stage", "375x647", "-toastKey", "fellOff"] + extra, lang); Thread.sleep(forTimeInterval: 1.2)
            let what = "\(tag) \(lang.0) \(size)", bubble = app.descendants(matching: .any)["toast.bubble"].firstMatch
            guard bubble.waitForExistence(timeout: 4) else { XCTFail(what); app.terminate(); continue }
            let bar = app.buttons["hint"].frame.midY - 24, line = bubble.frame, told = bubble.value as? String ?? ""
            shot("toast-\(tag)-\(lang.0)-\(size)"); print("TOAST \(what): \(told) \(line)")
            XCTAssertGreaterThanOrEqual(line.minY, bar - 0.5, "\(what): \(told)"); XCTAssertLessThanOrEqual(line.maxY, bar + 647, what)
            XCTAssertGreaterThanOrEqual(line.minX, app.buttons["nav.book"].frame.minX - 8.5, what); XCTAssertLessThanOrEqual(line.maxX, app.buttons["hint"].frame.maxX + 8.5, what)
            if told.hasPrefix("squares") {
                XCTAssertLessThan(line.maxY, app.buttons["fold.more"].frame.minY, what)
            } else {
                for t in tiles() { XCTAssertFalse(t.1.insetBy(dx: 1, dy: 1).intersects(line), "\(what): \(told) on \(t.0)") }
            }
            app.terminate()
        } } }
    }
    private func tiles() -> [(String, CGRect)] {
        var out: [(String, CGRect)] = []
        func walk(_ e: any XCUIElementSnapshot) { if e.identifier.hasPrefix("tile-"), !e.frame.isEmpty { out.append((e.identifier, e.frame)) }; e.children.forEach(walk) }
        if let s = try? app.snapshot() { walk(s) }
        XCTAssertFalse(out.isEmpty); return out
    }

    /// With the third page folded in, the paper above the book is free, and the rule line goes there, not over the title.
    func testTheRuleLineTakesTheFreePaper() {
        launch(114, ["-buttonControl", "YES"]); Thread.sleep(forTimeInterval: 0.8)
        app.buttons["crease"].tap(); Thread.sleep(forTimeInterval: 0.8)
        app.buttons["fold.close"].tap(); Thread.sleep(forTimeInterval: 1.6)
        XCTAssertEqual(f.probe("face"), "3", "folded in")
        let bubble = app.descendants(matching: .any)["toast.bubble"].firstMatch
        app.buttons["walk.tab"].tap(); XCTAssertTrue(app.buttons["step.left"].waitForExistence(timeout: 2)); app.buttons["step.left"].tap()
        XCTAssertTrue(bubble.waitForExistence(timeout: 3), "off the book: a line says so"); shot("line-folded-in")
        let line = bubble.frame   // while it is there
        XCTAssertFalse(line.isEmpty); XCTAssertGreaterThan(line.minY, app.buttons["hint"].frame.midY + 24, "under the bar: \(line)")
        app.buttons["walk.close"].tap(); XCTAssertTrue(app.buttons["walk.close"].waitForNonExistence(timeout: 2))
        for t in tiles() { XCTAssertFalse(t.1.insetBy(dx: 1, dy: 1).intersects(line), "\(line) on \(t.0)") }
    }
}
