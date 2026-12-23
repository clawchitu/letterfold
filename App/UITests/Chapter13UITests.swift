import XCTest

/// Vol. 4 chapter 13 「冰」 (levels 78–82: ice, thaw, shade, crack, take), each from its own launch, played from the
/// playthrough plan (UIPlanTests: the shipped solutions with every lean landing where the page really rests, and the
/// 300 ms rest that melts) with real one-finger drags on the page and real taps on the squares. A wrong rest would melt
/// the ice under her and send her home, and the plan would then fail its next tap. Screenshots after every act
/// (attachments; with TEST_RUNNER_LF_SHOTS=/dir also NNN-<id>-act<k>.png).
final class Chapter13UITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    static let levels: [(id: String, n: Int)] = [("ice", 78), ("thaw", 79), ("shade", 80), ("crack", 81), ("take", 82)]

    func testChapter13AllFiveLevels() {
        for (id, n) in Self.levels {
            app = XCUIApplication()
            app.launchArguments = ["-resetProgress", "YES", "-noOpener", "YES", "-noSlips", "YES", "-probe", "YES", "-startLevel", "\(n)",
                                   "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
            app.launchQuietly()
            f = FoldDriver(app: app)
            XCTAssertTrue(fold.waitForExistence(timeout: 8), id)
            Thread.sleep(forTimeInterval: 1)
            let name = app.descendants(matching: .any)["level.name"]
            XCTAssertTrue(name.label.contains("13-\(n - 77)"), "\(id): \(name.label)")
            shot("\(id)-start")
            let acts = level(id)
            XCTAssertFalse(acts.isEmpty, id)
            for k in acts.indices {
                play(id, [acts[k]], keepShut: true)
                // a lean is a rest: let the 300 ms melt land before the shot (the mist and the water are what it checks)
                Thread.sleep(forTimeInterval: 0.4)
                shot("\(id)-act\(k)")
            }
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "\(id) is won")
            shot("\(id)-won")
            app.terminate()
        }
    }

    /// 13-2, or `rows` in its place; no question about its ice then.
    private func launchThaw(rest: Int, _ rows: String? = nil, _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noOpener", "YES", "-noSlips", "YES", "-probe", "YES", "-startLevel", "79", "-buttonControl", "YES",
                               "-restDelay", "\(rest)", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + (rows.map { ["-levelMap", $0] } ?? []) + extra
        app.launchQuietly()
        f = FoldDriver(app: app)
        XCTAssertTrue(fold.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1)
        if rows == nil { XCTAssertEqual(ice, ["3,0", "2,2", "3,2"]) }
    }
    private var ice: [String] {
        [(3, 0), (2, 2), (3, 2)].filter { tile($0.0, $0.1).label.contains("冰") }.map { "\($0.0),\($0.1)" }
    }

    /// 13-2: a step asked for in the pause before the melt comes after the melt. It used to come first, over ice that was about to go. If the
    /// melt is her death there is no step.
    func testTheMeltComesBeforeAStep() {
        launchThaw(rest: 30)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(ice.count, 3, "still in the pause")
        shot("13-2-pause")
        tile(0, 2).tapVisible(0); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(ice, ["3,2"], "the rest first"); XCTAssertEqual(f.probe("me"), "0,2", "then the step")
        let said = f.probe("said")
        if let melt = said.range(of: "化成了水"), let there = said.range(of: "到了") { XCTAssertLessThan(melt.lowerBound, there.lowerBound, said) }
        else { XCTFail("the melt and the step in one: \(said)") }
        shot("13-2-melted-then-walked")
        app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(ice, ["3,2"], "the step is taken back, not the rest"); XCTAssertEqual(f.probe("me"), "0,1")

        app.buttons["restart"].tap(); Thread.sleep(forTimeInterval: 1)
        tile(2, 2).tap(); Thread.sleep(forTimeInterval: 1.6)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(f.probe("me"), "2,2")
        tile(1, 2).tapVisible(1); Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.probe("me"), "0,1", "the ice under her went: back at the start, and no step from there")
    }

    /// The melt is on screen when it happens, not at the next move.
    func testTheMeltShowsByItself() {
        launchThaw(rest: 1)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(ice, ["3,2"])
        shot("13-2-melted")
        app.terminate()
        launchThaw(rest: 1, nil, ["-highContrast", "YES"])
        shot("13-2-hc")
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(ice, ["3,2"])
        shot("13-2-hc-melted")
    }

    private func said(_ parts: String..., within: TimeInterval = 5, line: UInt = #line) {
        let end = Date().addingTimeInterval(within)
        var now = ""
        repeat {
            now = f.probe("said")
            var from = now.startIndex
            if parts.allSatisfy({ p in now.range(of: p, range: from..<now.endIndex).map { from = $0.upperBound; return true } ?? false }) { return }
            usleep(80_000)
        } while Date() < end
        XCTFail("not \(parts) in one, in this order: \(now)", line: line)
    }

    /// What a rest did is heard whole, however quick the next touch: a walk that began with a melt and is cut short hands the melt to the
    /// next words; if there are none (a finger that takes the page and moves it nowhere) it is said alone; a restart drops it.
    func testAMeltIsHeardWhenItsWalkIsCutShort() {
        // from (0,0) to (0,4) is ten steps, once the ice between has gone
        let maze = "S...____|~__.____|........|.___....|....___G"
        launchThaw(rest: 30, maze)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(tile(0, 1).label.contains("冰"), "still in the pause: \(tile(0, 1).label)")
        tile(0, 4).tapVisible(0); tile(0, 0).tapVisible(0)
        said("化成了水", "到了，第1行第1列")
        XCTAssertFalse(f.probe("said").contains("第5行"), "the first walk was cut short: \(f.probe("said"))")
        tile(1, 0).tapVisible(1); said("到了，第1行第2列")
        XCTAssertFalse(f.probe("said").contains("化成了水"), "told once")

        app.buttons["restart"].tap(); Thread.sleep(forTimeInterval: 1)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        tile(0, 4).tapVisible(0); app.buttons["restart"].tap()
        Thread.sleep(forTimeInterval: 2.5)
        XCTAssertFalse(f.probe("said").contains("化成了水"), "begun again: \(f.probe("said"))")

        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        tile(0, 4).tapVisible(0)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.62)).press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.62)), withVelocity: 600, thenHoldForDuration: 0)
        said("化成了水")
        XCTAssertFalse(f.probe("said").contains("到了"), "said alone: \(f.probe("said"))")
        XCTAssertNotEqual(f.probe("me"), "0,4", "cut short")
    }

    /// The step that begins with a melt wins at once: the melt comes with the win's words, not in the middle of its animation, nor cut off by it.
    func testAMeltIsHeardWithTheWinItBegan() {
        launchThaw(rest: 30, "S.~.____|G...____")
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        tile(0, 1).tapVisible(0)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8))
        said("化成了水", "送到了")
    }

    /// Laid flat the river freezes at once: a step that lands the page still turning says so with where it gets to.
    func testAFreezeIsHeardWithTheStepThatLandedThePage() {
        launchThaw(rest: 1, "S.~.____|....___G", ["-hingeSlow", "12"])
        app.buttons["fold.lean"].tap()
        said("化成了水", within: 15)
        app.buttons["fold.open"].tap(); usleep(500_000)
        XCTAssertNotEqual(f.probe("angle"), "0", "still turning")
        tile(0, 1).tapVisible(0)
        said("河又冻上", "到了，第2行第1列")
        XCTAssertTrue(tile(2, 0).label.contains("冰"), tile(2, 0).label)
    }

    /// Issue #4, on 13-2: a new fold quicker than the pause, then an undo: the page is back where it never rested, so it rests now, and the
    /// ice melts after all. A rest that has had its effect is not taken twice.
    func testUndoRestsWhereThePageNeverDid() {
        launchThaw(rest: 5)
        app.buttons["fold.lean"].tap(); usleep(500_000)
        app.buttons["fold.open"].tap(); usleep(700_000)
        XCTAssertEqual(f.phys(), 180); XCTAssertEqual(ice.count, 3, "the page moved on: no rest")
        app.buttons["undo"].tap(); usleep(300_000)
        XCTAssertNotEqual(f.phys(), 180); XCTAssertEqual(ice.count, 3, "nor yet")
        shot("13-2-undone")
        Thread.sleep(forTimeInterval: 6)
        XCTAssertEqual(ice, ["3,2"], "the rest it owed"); XCTAssertEqual(f.probe("me"), "0,1", "and nobody drowned")
        shot("13-2-rested")
        tile(0, 2).tapVisible(0); Thread.sleep(forTimeInterval: 1)
        app.buttons["undo"].tap()
        Thread.sleep(forTimeInterval: 6)
        XCTAssertEqual(ice, ["3,2"]); XCTAssertEqual(f.probe("me"), "0,1")
    }
}

/// The 「?」 visual guide on ch. 13 (hint-skip ②): -guideDemo presses 「?」 when it wakes and does each step 3.5 s after it
/// is shown, at the guide's own angles — every rest it asks for must melt the right ice, so following it wins.
final class Chapter13GuideUITests: XCTestCase {
    func testGuideWinsEveryIceLevel() {
        for (id, n) in Chapter13UITests.levels {
            let app = XCUIApplication()
            app.launchArguments = ["-resetProgress", "YES", "-noOpener", "YES", "-noSlips", "YES", "-fold.slipsIntroduced", "YES",
                                   "-screen", "level", "-startLevel", "\(n)", "-hintAfter", "1", "-guideDemo", "YES", "-noOpener", "YES",
                                   "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launchQuietly()
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 90), "\(id): following the guide wins")
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "guide-\(id)"; a.lifetime = .keepAlways; add(a)
            app.terminate()
        }
    }
}
