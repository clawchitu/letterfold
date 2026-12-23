import XCTest

/// Vol. 5 chapter 17 「应」 (levels 97–101): every letter from start to finish with real one-finger drags and real taps, both figures
/// checked after every step against levels.json's solution; the last one goes on to the chapter's letter and the map. Then a death of
/// each, undo and restart; the Duo's inner layout; high contrast. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class Chapter17UITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    /// The solutions: you and her after each act. `at` is on the page you stand on; the shut book has one square per stack, columns 0–3.
    enum Act {
        /// Tap your next square; she ends on `her`.
        case step(Int, Int, her: (Int, Int))
        /// Lean to a page angle inside the range where the rest of the solution holds (the hint's own angle is in it).
        case lean(Int, tol: Int, her: (Int, Int))
        case shut(her: (Int, Int)), open(her: (Int, Int))
        /// The act that wins: she is on your square.
        case last(Int, Int), lastShut
    }
    static let levels: [(id: String, n: Int, acts: [Act])] = [
        ("turn17", 97, [.step(0, 1, her: (7, 1)), .lastShut]),
        ("ride17", 98, [.step(5, 0, her: (0, 3)), .step(6, 0, her: (0, 3)), .step(5, 0, her: (1, 3)), .lean(55, tol: 8, her: (1, 3)),
                        .step(4, 0, her: (2, 3)), .open(her: (3, 3)), .step(5, 0, her: (3, 3)), .step(6, 0, her: (3, 3)), .step(6, 1, her: (3, 3)),
                        .step(6, 2, her: (3, 3)), .shut(her: (3, 3)), .step(2, 2, her: (3, 3)), .step(2, 3, her: (3, 3)), .last(3, 3)]),
        ("shut17", 99, [.step(4, 1, her: (0, 3)), .step(4, 2, her: (0, 3)), .step(5, 2, her: (0, 3)), .step(5, 3, her: (0, 3)), .step(5, 2, her: (0, 2)),
                        .lean(31, tol: 2, her: (0, 2)), .step(4, 2, her: (1, 2)), .step(4, 1, her: (1, 1)), .lean(47, tol: 7, her: (2, 1)),
                        .step(4, 0, her: (2, 0)), .shut(her: (2, 0)), .step(2, 0, her: (1, 0)), .step(1, 0, her: (0, 0)), .last(0, 0)]),
        ("over17", 100, [.step(5, 3, her: (1, 0)), .step(5, 2, her: (1, 0)), .shut(her: (1, 0)), .step(1, 2, her: (0, 0)), .step(0, 2, her: (0, 0)),
                         .step(1, 2, her: (1, 0)), .lean(47, tol: 7, her: (1, 0)), .step(1, 3, her: (1, 0)), .step(2, 3, her: (1, 0)),
                         .lean(70, tol: 7, her: (1, 0)), .step(3, 2, her: (1, 0)), .step(3, 1, her: (1, 0)),
                         .step(3, 0, her: (1, 0)), .shut(her: (1, 0)), .step(2, 0, her: (0, 0)), .step(1, 0, her: (0, 0)), .last(0, 0)]),
        ("kept17", 101, [.step(0, 1, her: (4, 2)), .shut(her: (4, 2)), .lean(42, tol: 6, her: (4, 2)), .step(1, 1, her: (4, 2)), .step(2, 1, her: (4, 2)),
                         .step(2, 2, her: (4, 3)), .step(3, 2, her: (4, 3)), .step(2, 2, her: (5, 3)), .step(2, 1, her: (5, 2)), .step(1, 1, her: (6, 2)),
                         .step(1, 0, her: (6, 2)), .lean(55, tol: 3, her: (6, 2)), .step(2, 1, her: (6, 2)), .step(2, 2, her: (6, 2)),
                         .step(3, 2, her: (5, 2)), .shut(her: (5, 2)), .last(2, 2)]),
    ]

    func launch(_ n: Int, inner: Bool = false, _ extra: [String] = [], reset: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = (reset ? ["-resetProgress", "YES"] : []) + ["-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-buttonControl", "YES",
                               "-startLevel", "\(n)", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + (inner ? ["-duoInnerSim", "YES"] : []) + extra
        app.launchQuietly()
        f = FoldDriver(app: app, vertical: inner)
        XCTAssertTrue(fold.waitForExistence(timeout: 8), "\(n)")
        Thread.sleep(forTimeInterval: 1.2)
    }

    /// Shut, either square of a stack will do.
    private func cell(_ c: Int, _ r: Int) -> String { f.phys() == 0 && c > 3 ? "\(7 - c),\(r)" : "\(c),\(r)" }
    private func probed(_ key: String) -> String {
        let p = f.probe(key).split(separator: ",").compactMap { Int($0) }
        return p.count == 2 ? cell(p[0], p[1]) : f.probe(key)
    }
    private func expect(_ key: String, _ c: Int, _ r: Int, _ what: String) {
        let until = Date().addingTimeInterval(4)
        while Date() < until { if probed(key) == cell(c, r) { return }; usleep(80_000) }
        shot("fail-\(key)")
        XCTFail("\(what): \(key) at \(probed(key)), not \(cell(c, r)); page \(f.phys())°, said \(f.probe("said"))")
    }

    func play(_ id: String, _ acts: [Act], shots: Set<Int> = []) {
        run(id, acts, shots: shots)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "\(id) is won")
        let you = app.descendants(matching: .any)["figure"], her = app.descendants(matching: .any)["figure.her"]
        if you.exists && her.exists { XCTAssertNotEqual(you.frame.midX, her.frame.midX, accuracy: 4, "\(id): side by side, not one on the other") }
    }
    private func run(_ id: String, _ acts: [Act], shots: Set<Int> = []) {
        for (k, act) in acts.enumerated() {
            let what = "\(id) act \(k)"
            switch act {
            case let .step(c, r, her):
                f.walk(c, r, wait: 0.5)
                expect("me", c, r, what); expect("her", her.0, her.1, what)
            case let .lean(p, tol, her):
                // from shut the page comes up freely; a page she or you ride on is crept, never past the target
                // (17-3's 29–33 is too fine for that on the inner display: `lean` comes back up to it, as a hand watching the readout does)
                let got = tol < 3 && f.vertical ? f.lean(to: p, tol: tol) : f.creep(to: p, tol: tol)
                XCTAssertLessThanOrEqual(abs(got - p), tol, "\(what): leans to \(p), at \(got)")
                expect("her", her.0, her.1, what)
            case let .shut(her): shut(); XCTAssertEqual(f.phys(), 0, what); expect("her", her.0, her.1, what)
            case let .open(her):
                if f.vertical { f.dragX(0.26, 0.97) } else { f.drag(0.78, 0.22) }
                XCTAssertEqual(f.phys(), 180, what); expect("her", her.0, her.1, what)
            case let .last(c, r): f.walk(c, r, wait: 0.2)
            case .lastShut: shut()
            }
            if shots.contains(k) { shot("\(id)-act\(k)") }
        }
    }
    private func shut() { if f.vertical { f.dragX(0.74, 0.03) } else { f.drag(f.grip.close, f.grip.open) } }

    func testEveryLetterToTheEnd() {
        for (id, n, acts) in Self.levels where id != "kept17" {
            launch(n)
            XCTAssertTrue(app.descendants(matching: .any)["level.name"].label.contains("17-\(n - 96)"))
            if id == "turn17" { shot("turn17-start") }
            play(id, acts, shots: id == "shut17" ? [6] : id == "ride17" ? [4] : id == "over17" ? [9] : [])
            if id == "turn17" { shot("turn17-won") }
            app.terminate()
        }
        // the last one, on a 1.1 save that has everything before it: the chapter's letter, then 卷五's page of the map
        launch(101, ["-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river,turn17,ride17,shut17,over17)"], reset: false)
        play("kept17", Self.levels[4].acts)
        app.buttons["win.next"].tap()
        letter(17)
        let title = app.descendants(matching: .any)["map.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 6), "back on the map")
        XCTAssertEqual(title.label, "回信")
    }

    /// over17 shut while you stand on a shadow: it goes, and the stone that cast it comes down. ride17 shut at once: the stone facing her.
    /// Undo gives back the page as it was, restart the start.
    func testBothDeathsUndoAndRestart() {
        launch(100)
        run("over17", Array(Self.levels[3].acts.prefix(8)))
        let leaning = f.phys()
        shut()
        expect("me", 4, 3, "home"); expect("her", 1, 0, "home")
        let said = f.probe("said")
        XCTAssertTrue(said.contains("压住了你") || said.contains("掉了下去"), said)
        app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.phys(), leaning, accuracy: 1); expect("me", 1, 3, "undone"); expect("her", 1, 0, "undone")
        app.terminate()

        launch(98, ["-hingeSlow", "4"])   // the death stays on screen four times as long: time for a picture
        shut()
        until("loss", "1"); XCTAssertTrue(f.probe("toast").contains("石头压住了她"), f.probe("toast")); XCTAssertEqual(f.phys(), 0)
        shot("ride17-her-death")
        until("said", "石头压住了她"); expect("me", 4, 0, "home"); expect("her", 0, 3, "home"); XCTAssertEqual(f.phys(), 180)
        app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.phys(), 180)
        f.walk(5, 0, wait: 0.6); f.walk(6, 0, wait: 0.6); f.walk(5, 0, wait: 0.6); expect("her", 1, 3, "ride17")
        app.buttons["restart"].tap()
        until("said", "已重新开始"); expect("me", 4, 0, "restarted"); expect("her", 0, 3, "restarted")
    }
    private func until(_ key: String, _ want: String) {
        let end = Date().addingTimeInterval(5)
        while Date() < end { if f.probe(key).contains(want) { return }; usleep(60_000) }
        shot("fail-\(key)")
        XCTFail("\(key): \(f.probe(key)), not \(want); said \(f.probe("said"))")
    }

    /// The side-on turn (the Duo's inner display): shut17 steps on the lifted page while it leans.
    func testInnerDisplay() throws {
        launch(99, inner: true)
        try XCTSkipIf(app.frame.width < 460, "on a window this narrow a finger cannot stop the page within 17-3's few degrees: run it on the foldable")
        play("shut17-inner", Self.levels[2].acts, shots: [6])
    }
    /// And over17 under it; its angles leave a finger room on a phone's window too.
    func testInnerDisplayUnderThePage() {
        launch(100, inner: true); play("over17-inner", Self.levels[3].acts)
    }

    func testHighContrast() {
        launch(99, ["-highContrast", "YES"])
        play("shut17-hc", Array(Self.levels[2].acts), shots: [6])
        shot("shut17-hc-won")
    }

    /// 17-2 with the page upright, plain and in high contrast.
    func testUpright() {
        for hc in [false, true] {
            launch(98, hc ? ["-highContrast", "YES"] : [])
            XCTAssertLessThanOrEqual(abs(f.lean(to: 90) - 90), 2)
            shot("ride17-upright\(hc ? "-hc" : "")"); app.terminate()
        }
    }

    /// 17-3 to the end with Reduce Motion, and again at the largest text size.
    func testReduceMotionAndLargestText() {
        launch(99, ["-reduceMotion", "YES"]); play("shut17-rm", Self.levels[2].acts, shots: [6]); shot("shut17-rm-won"); app.terminate()
        launch(99, ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        f.grip = (0.52, 0.79)
        play("shut17-ax", Self.levels[2].acts, shots: [6]); shot("shut17-ax-won")
    }

    /// 「?」 all the way, on every level: each step solved from where the two of you stand, and followed (-guideDemo).
    func testTheGuideWinsEveryLevel() {
        for (id, n, _) in Self.levels {
            launch(n, ["-hintAfter", "1", "-guideDemo", "YES"])
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 180), "\(id): following the guide wins; \(f.probe("me")) \(f.probe("her")) \(f.probe("toast"))")
            app.terminate()
        }
    }

    /// 17-2: off on your own the 「?」 goes from where you are; walked into a corner nothing leads out of, it says so, and one tap takes back as many
    /// moves as it needs.
    func testTheGuideStartsFromHereOrLeadsBack() {
        launch(98, ["-hintAfter", "1"])
        Thread.sleep(forTimeInterval: 1)
        let back = app.buttons["guide.back"]
        f.walk(5, 0); f.walk(6, 0)
        app.buttons["hint"].tap(); until("toast", "她只在等的时候落后")   // the level's opening hint first, as everywhere
        app.buttons["hint"].tap()
        until("toast", "沿虚线走到圈里"); XCTAssertFalse(back.exists)
        shot("ride17-guide")
        f.walk(6, 1)                                 // not where it said: she is left where nothing brings her to you
        XCTAssertFalse(back.exists, "nothing is said of it unasked"); XCTAssertEqual(f.probe("stuck"), "0")
        f.walk(6, 2); f.walk(6, 1)
        app.buttons["hint"].tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5)); until("said", "从这里走不通了")
        shot("ride17-lost")
        f.walk(6, 2)
        XCTAssertTrue(back.waitForNonExistence(timeout: 3), "offered for where you stood, not for here")
        app.buttons["hint"].tap()
        XCTAssertTrue(back.waitForExistence(timeout: 5)); back.tap()
        expect("me", 6, 0, "the last square with a way on")
        XCTAssertTrue(back.waitForNonExistence(timeout: 3))
        until("toast", "沿虚线走到圈里")                // and on from there, unasked
        shot("ride17-back")
        XCTAssertFalse(back.exists)
    }

    /// Slow to answer: the sign says that it is at work, and pressing again does not begin again.
    func testPressingAgainWaitsForTheSameAnswer() {
        launch(98, ["-hintAfter", "1", "-solveSlow", "6"])
        f.walk(5, 0); f.walk(6, 0); f.walk(6, 1)         // nothing helps here
        app.buttons["hint"].tap()
        let asked = Date()
        until("thinking", "1")
        Thread.sleep(forTimeInterval: 1.5)
        app.buttons["hint"].tap(); app.buttons["hint"].tap()
        XCTAssertLessThan(Date().timeIntervalSince(asked), 6, "pressed while it is still at work")
        XCTAssertTrue(app.buttons["guide.back"].waitForExistence(timeout: max(0.5, 9 - Date().timeIntervalSince(asked))), "six seconds from the first press")
        until("thinking", "0")
        // moved on meanwhile: nobody waits for that answer
        f.walk(6, 2); app.buttons["hint"].tap(); until("thinking", "1")
        f.walk(6, 1); XCTAssertEqual(f.probe("thinking"), "0")
    }

    /// Whatever becomes of the position while the answer is worked out, that answer is never shown or said, and the sign is still again.
    func testAnAnswerThatComesTooLateIsNeverShown() {
        func ask(_ squares: [(Int, Int)]) {
            launch(98, ["-hintAfter", "1", "-solveSlow", "5"])
            for (c, r) in squares { f.walk(c, r) }
            app.buttons["hint"].tap(); until("thinking", "1")
        }
        func nothingComes(_ what: String) {
            let end = Date().addingTimeInterval(6)
            while Date() < end {
                XCTAssertEqual(f.probe("thinking"), "0", what)
                XCTAssertFalse(app.buttons["guide.back"].exists, what)
                for w in ["从这里走不通了", "沿虚线", "她只在等的时候落后"] { XCTAssertFalse((f.probe("said") + f.probe("toast")).contains(w), "\(what): \(w)") }
                usleep(300_000)
            }
            app.terminate()
        }
        let lost = [(5, 0), (6, 0), (6, 1)]
        ask(lost); app.buttons["undo"].tap(); until("said", "已撤销"); nothingComes("undo")
        ask(lost); app.buttons["restart"].tap(); until("said", "已重新开始"); nothingComes("restart")
        ask([]); f.drag(0.30, 0.88); until("said", "石头压住了她"); nothingComes("a death, and the start again")
        ask(lost); app.buttons["nav.book"].tap()
        XCTAssertTrue(app.buttons["map.continue"].waitForExistence(timeout: 5)); app.buttons["map.continue"].tap()
        XCTAssertTrue(fold.waitForExistence(timeout: 8)); nothingComes("another level")
    }

    /// Lost before the first 「?」: it says so at once, not the opening hint.
    func testTheFirstHintWhereNothingHelpsLeadsBack() {
        launch(98, ["-hintAfter", "1"])
        f.walk(5, 0); f.walk(6, 0); f.walk(6, 1)
        app.buttons["hint"].tap()
        XCTAssertTrue(app.buttons["guide.back"].waitForExistence(timeout: 5)); until("said", "从这里走不通了")
        app.buttons["guide.back"].tap(); expect("me", 6, 0, "one back")
    }
}
