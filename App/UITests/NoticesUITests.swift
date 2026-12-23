import XCTest

/// What is said at the foot of the screen: 「下页还有 N 行」 and its small mark, the words of the button footer, the slips' text at the
/// largest size; and the rule line, which keeps to the free paper. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class NoticesUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    static let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    static let langs = [("zh-Hans", "zh_CN"), ("en", "en_US"), ("ja", "ja_JP"), ("ko", "ko_KR")]
    /// Six rows of extra-large squares: they run on below the screen. The goal is one step away.
    static let tall = ["-largeGrid", "YES", "-levelMap", "SG......|........|........|........|........|........"]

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

    /// The sentence for 4 s, then the mark in the corner; a tap brings the sentence back for as long; at the last row there is neither.
    func testTheRowsBelowAreToldAndThenMarked() {
        for (tag, n, extra, still) in [("largest", 114, Self.largest + ["-buttonControl", "YES"], false), ("squares", 99, Self.tall, false), ("still", 99, Self.tall + ["-reduceMotion", "YES"], true)] as [(String, Int, [String], Bool)] {
            launch(n, extra)
            XCTAssertTrue(whole.waitForExistence(timeout: 3), "\(tag): told at once"); shot("rows-\(tag)")
            let words = whole.label; XCTAssertTrue(words.contains("两指滑动"), words); XCTAssertFalse(mark.exists, tag)
            XCTAssertTrue(app.frame.contains(whole.frame), "\(tag): \(whole.frame)")
            XCTAssertTrue(mark.waitForExistence(timeout: 7), "\(tag): then the mark"); Thread.sleep(forTimeInterval: 0.8); shot("mark-\(tag)")
            XCTAssertFalse(whole.exists, tag); XCTAssertEqual(mark.label, words, "\(tag): read as the sentence")
            XCTAssertGreaterThanOrEqual(min(mark.frame.width, mark.frame.height), 43.8, "\(tag): \(mark.frame)")
            XCTAssertEqual(mark.frame.maxX, app.frame.maxX - 12, accuracy: 1.5, tag)
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: mark.frame.midX, dy: mark.frame.midY)).tap()
            XCTAssertTrue(whole.waitForExistence(timeout: 2), "\(tag): a tap"); let back = Date()
            XCTAssertTrue(mark.waitForExistence(timeout: 7), tag); XCTAssertGreaterThan(Date().timeIntervalSince(back), 2.5, "\(tag): for as long")
            app.terminate()
        }
        launch(99, Self.tall + ["-bookFoot", "2.5"])
        XCTAssertTrue(whole.waitForExistence(timeout: 2)); Thread.sleep(forTimeInterval: 3)
        XCTAssertFalse(whole.exists || mark.exists, "the last row is in view"); shot("rows-foot")
    }

    /// Delivered, or under a slip, neither is there; the slip put away, the sentence begins its 4 s.
    func testTheRowsBelowGiveWay() {
        for wait in [0.5, 6] {
            launch(99, Self.tall); XCTAssertTrue((wait < 1 ? whole : mark).waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 0.5)
            app.descendants(matching: .any)["tile-1-0"].firstMatch.tap()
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

    /// At the largest text every slip shows two lines of its text at least, and lies on the screen.
    func testEverySlipShowsTwoLines() {
        for (n, id) in [(2, "stone"), (4, "door"), (5, "ink"), (6, "tab"), (14, "shadow"), (15, "press"), (17, "ride"), (26, "glue"), (36, "turn"), (43, "wet"), (49, "lamp"), (52, "gate"), (55, "roll"), (62, "crane"),
                        (68, "fro"), (73, "trifold"), (78, "ice"), (83, "slide"), (87, "mirror"), (92, "thaw"), (97, "reply"), (102, "ferry"), (107, "seal"), (114, "send")] {
            let all = ["stone", "door", "ink", "tab", "shadow", "press", "ride", "glue", "turn", "wet", "lamp", "gate", "roll", "crane", "fro", "trifold", "ice", "slide", "mirror", "thaw", "reply", "ferry", "seal", "send"]
            app = XCUIApplication()
            app.launchArguments = ["-noOpener", "YES", "-probe", "YES", "-slipStill", "YES", "-startLevel", "\(n)", "-fold.slipsSeen", "(\(all.filter { $0 != id }.joined(separator: ",")))", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + Self.largest
            app.launchQuietly(); f = FoldDriver(app: app)
            let slip = app.descendants(matching: .any)["slip"].firstMatch
            guard slip.waitForExistence(timeout: 8) else { XCTFail("\(id): no slip on level \(n)"); app.terminate(); continue }
            Thread.sleep(forTimeInterval: 1)
            XCTAssertGreaterThanOrEqual(Int(f.probe("slipLines")) ?? 0, 2, "\(id): lines in view")
            XCTAssertTrue(app.frame.insetBy(dx: -0.5, dy: -0.5).contains(slip.frame), "\(id): \(slip.frame)")
            if ["send", "trifold", "roll", "crane", "fro", "seal"].contains(id) { shot("slip-\(id)") }
            app.terminate()
        }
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
        XCTAssertGreaterThan(bubble.frame.minY, app.buttons["hint"].frame.midY + 24, "under the bar: \(bubble.frame)")
        app.buttons["walk.close"].tap()
        for t in app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'tile-'")).allElementsBoundByIndex where t.exists && !t.frame.isEmpty {
            XCTAssertFalse(t.frame.insetBy(dx: 1, dy: 1).intersects(bubble.exists ? bubble.frame : .zero), t.identifier)
        }
    }
}
