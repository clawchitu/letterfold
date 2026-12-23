import XCTest

/// Vol. 5's rule, on small boards of its own (-levelMap with -levelReply on 3-2's slot): she answers every step, and all of it is said;
/// both deaths, undo and restart bring her along; meeting her neither shuts nor opens the book. Also here: a page touched while it
/// is still turning (-hingeSlow) ends up where it was going.
final class HerUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    override func setUp() { continueAfterFailure = false }

    /// `rows`: a board of the test's own where she answers; nil: 3-3 as it is.
    func launch(_ rows: String?, reply: Bool = true, _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "15"]
                            + (rows.map { ["-levelMap", $0] + (reply ? ["-levelReply", "YES"] : []) } ?? []) + [
                               "-buttonControl", "YES", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra
        app.launchQuietly()
        f = FoldDriver(app: app, vertical: extra.contains("-duoInnerSim"))
        XCTAssertTrue(f.fold.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.2)
    }
    /// Wait for a probe field to be (or to hold) something.
    func wait(_ key: String, _ want: String, exact: Bool = false, _ time: TimeInterval = 5, line: UInt = #line) {
        let until = Date().addingTimeInterval(time)
        while Date() < until { let v = f.probe(key); if exact ? v == want : v.contains(want) { return }; usleep(80_000) }
        XCTFail("\(key): \(f.probe(key)), not \(want)", line: line)
    }

    func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["LF_SHOTS"] else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }

    func testSheAnswersAndIsHeard() {
        launch("........|.S.....G|........")
        wait("said", "她在第2行第8列")
        XCTAssertFalse(f.tile(7, 1).label.contains("终点"), f.tile(7, 1).label)
        XCTAssertTrue(f.tile(7, 1).label.contains("她在这里"), f.tile(7, 1).label)
        f.tile(2, 1).tap()
        wait("said", "她走到第2行第7列"); wait("her", "6,1", exact: true)
        XCTAssertTrue(f.tile(6, 1).label.contains("她在这里")); XCTAssertFalse(f.tile(7, 1).label.contains("她在这里"))
        app.buttons["undo"].tap()
        wait("said", "已撤销"); wait("said", "她在第2行第8列"); wait("her", "7,1", exact: true)
        f.tile(0, 1).tap()
        wait("said", "她等着：到书边了"); wait("her", "7,1", exact: true); wait("toast", "她等着：到书边了")
        app.buttons["restart"].tap()
        wait("said", "已重新开始"); wait("said", "她在第2行第8列"); wait("me", "1,1", exact: true)
        // a longer walk: every wait is counted, and where she ends is said
        f.tile(0, 0).tap()
        wait("me", "0,0", exact: true); wait("said", "她走到第1行第8列"); wait("said", "她等着")
        app.buttons["undo"].tap(); wait("me", "1,1", exact: true)
        // the meeting: the book stays shut, no seal, and the caption is there
        f.tile(0, 1).tap(); wait("me", "0,1", exact: true)
        f.drag(0.30, 0.86)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 6))
        XCTAssertEqual(f.phys(), 0, "the book does not open for the meeting")
        wait("said", "送到了")
    }

    /// The ice goes from under her in the pause before the melt (ch. 13's rest): the tap that hurried it takes no step, neither at once
    /// nor when her death has been seen.
    func testAStepThatMeltsTheIceUnderHerIsNotTaken() {
        launch(".G~.___x|...S....", ["-restDelay", "30"])
        f.tile(2, 1).tap(); wait("me", "2,1", exact: true); wait("her", "2,0", exact: true)
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(f.probe("her"), "2,0", "still in the pause")
        f.tile(1, 1).tap()
        wait("me", "3,1", exact: true); wait("her", "1,0", exact: true); wait("loss", "0", exact: true)
        XCTAssertEqual(f.phys(), 180, "laid flat")
        XCTAssertTrue(f.probe("said").contains("她脚下的冰化了"), f.probe("said"))
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.probe("me"), "3,1", "and no step from the start")
    }

    /// At its real speed a death stays about a second, hers as long as yours; and then the page turns back, it does not vanish.
    func testADeathIsShortAndThePageTurnsBack() {
        for (rows, whose) in [(".__.S.._|___.__._|.x.___._|G._._.xx", "她"), (".S.....x|........|G.......", "你")] {
            launch(rows)
            if whose == "你" { f.tile(0, 0).tap(); wait("her", "1,2", exact: true) }
            let p = { (y: Double) in self.app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
            p(0.30).press(forDuration: 0.08, thenDragTo: p(0.86), withVelocity: 700, thenHoldForDuration: 0)
            wait("loss", "1", exact: true, 3)
            let seen = Date()
            wait("loss", "0", exact: true, 6)
            XCTAssertLessThan(Date().timeIntervalSince(seen), 2.2, whose)
            XCTAssertEqual(f.phys(), 180)
            app.terminate()
        }
        launch(".__.S.._|___.__._|.x.___._|G._._.xx", ["-hingeSlow", "8"])
        let end = Date().addingTimeInterval(20)
        f.drag(0.30, 0.86)
        var turning = false
        while !turning, Date() < end { turning = f.probe("loss") == "1" && (20...160).contains(f.phys()) && f.probe("her") == "0,3" }
        XCTAssertTrue(turning, "seen on its way back, everybody at the start")
        shot("death-turning-back")
        wait("loss", "0", exact: true, 8); XCTAssertEqual(f.phys(), 180)
    }

    /// A 15° step asked for while a death is on screen ends the pause and is not taken: it was a step from where the page was.
    func testAFoldStepInADeathOnlyEndsIt() {
        for id in ["fold.more", "fold.less"] {
            launch(".G~.___x|...S....", ["-hingeSlow", "4"])
            f.tile(2, 1).tap(); wait("her", "2,0", exact: true)
            app.buttons["fold.lean"].tap()                // the shadow comes over the ice she stands on
            wait("loss", "1", exact: true, 12)
            app.buttons[id].tap()
            wait("loss", "0", exact: true, 2)
            Thread.sleep(forTimeInterval: 1.5)
            XCTAssertEqual(f.phys(), 180, id); XCTAssertEqual(f.probe("me"), "3,1", id)
            app.terminate()
        }
    }

    func testEitherDeathIsToldOnce() {
        // her start faces a stone: closing at once would lose her at every step of the turn
        launch(".__.S.._|___.__._|.x.___._|G._._.xx")
        f.drag(0.30, 0.86)
        wait("said", "石头压住了她"); wait("her", "0,3", exact: true); wait("me", "4,0", exact: true)
        XCTAssertEqual(f.probe("said").components(separatedBy: "石头压住了她").count, 2, f.probe("said"))
        XCTAssertEqual(f.phys(), 180, "the level starts again, laid flat")
        app.buttons["undo"].tap()
        wait("said", "已撤销"); XCTAssertEqual(f.phys(), 180)
        // yours: under the stone facing (0, 0)
        launch(".S.....x|........|G.......")
        f.tile(0, 0).tap(); wait("her", "1,2", exact: true)
        f.drag(0.30, 0.86)
        wait("said", "压住了你"); wait("her", "0,2", exact: true); wait("me", "1,0", exact: true); XCTAssertEqual(f.phys(), 180)
        app.buttons["undo"].tap()
        wait("me", "0,0", exact: true); wait("her", "1,2", exact: true)
    }

    /// One tap is one caption, however often she waits on the way; the third time her pose has to do.
    func testAWaitIsCaptionedOncePerTap() {
        launch("........|...S...G|........")
        for k in 0..<3 {
            f.tile(0, 1).tap(); wait("me", "0,1", exact: true)
            wait("said", "她等了3次：到书边了")   // the reason once, though she waited for it three times
            if k < 2 { wait("toast", "她等着：到书边了", exact: true) } else { XCTAssertEqual(f.probe("toast"), "") }
            app.buttons["undo"].tap(); wait("me", "3,1", exact: true); wait("toast", "", exact: true, 8)
        }
    }

    /// Two waits on one walk, each for a reason of its own: both are said, as they came.
    func testEveryReasonOfAWalkIsSaid() {
        launch(".S.....G|._.....x|........")
        f.tile(0, 1).tap(); wait("me", "0,1", exact: true)
        wait("said", "她等了2次：到书边了；石头挡住了"); wait("her", "7,0", exact: true)
        app.terminate()
        // the edge, the stone, the edge again: three waits, two reasons
        launch("_.S....G|.._....x|........")
        f.tile(0, 1).tap(); wait("me", "0,1", exact: true)
        wait("said", "她等了3次：到书边了；石头挡住了"); wait("her", "7,0", exact: true)
    }

    /// The 「她」 rotor cannot be turned from here, but where it goes can be read, and that there is something to land on: her square, by
    /// itself where the page she is on leans and is not walked on. Upright and side-on.
    func testHerRotorAlwaysHasASquareToLandOn() {
        for side in [[], ["-duoInnerSim", "YES"]] as [[String]] {
            func lands(_ c: Int, _ r: Int, _ what: String, line: UInt = #line) {
                wait("herRotor", "\(c),\(r)", exact: true, line: line)
                let t = f.tile(c, r)
                XCTAssertTrue(t.waitForExistence(timeout: 3), "\(what) \(side)", line: line)
                XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "tile-\(c)-\(r)").count, 1, "\(what) \(side)", line: line)
                XCTAssertTrue(t.label.contains("她在这里"), "\(what) \(side): \(t.label)", line: line)
            }
            let board = "..x.....|.S.....G|........"
            launch(board, side)
            lands(7, 1, "flat"); XCTAssertEqual(f.probe("objects"), "2,0", "her start is no object")
            f.walk(2, 1); wait("her", "6,1", exact: true); lands(6, 1, "after a step"); XCTAssertEqual(f.probe("objects"), "2,0")
            app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1.5)
            XCTAssertEqual(f.phys(), 45); lands(6, 1, "leaning at 45")
            XCTAssertFalse(f.tile(5, 1).exists, "only hers, not the page \(side)")
            app.buttons["fold.close"].tap(); wait("angle", "0", exact: true); Thread.sleep(forTimeInterval: 0.5)
            lands(1, 1, "shut")
            app.terminate()
            launch(board, side + ["-startAngle", "40"])   // the page just lifted, still seen from the front
            XCTAssertEqual(f.phys(), 140); lands(7, 1, "at 140"); XCTAssertFalse(f.tile(5, 1).exists, "only hers \(side)")
            app.terminate()
        }
        // where she does not walk there is no such rotor, and the goal is an object
        launch("..x.....|.S.....G|........", reply: false)
        XCTAssertEqual(f.probe("herRotor"), ""); XCTAssertEqual(f.probe("her"), ""); XCTAssertEqual(f.probe("objects"), "2,0 7,1")
    }

    /// Either death is on screen for a while with its reason, before the level lies flat again. A tap on the board meanwhile only ends the
    /// while, a drag has the page then; undo and restart are done at once. The same with Reduce Motion. (-hingeSlow makes the while longer.)
    func testADeathIsSeenAndATouchEndsIt() {
        for extra in [[], ["-reduceMotion", "YES"]] {
            launch(".S.....x|........|G.......", ["-hingeSlow", "4"] + extra)
            func die() {
                f.tile(0, 0).tap(); wait("me", "0,0", exact: true); wait("her", "1,2", exact: true)
                app.buttons["fold.close"].tap()
                wait("loss", "1", exact: true, 8)
                wait("angle", "0", exact: true, 1); XCTAssertEqual(f.probe("me"), "0,0", "where you were"); XCTAssertEqual(f.probe("her"), "1,2")
                XCTAssertTrue(f.probe("toast").contains("压住了你"), f.probe("toast"))
            }
            die()
            Thread.sleep(forTimeInterval: 0.6)   // the stone is down
            shot("death-yours\(extra.isEmpty ? "" : "-rm")")
            f.tile(0, 0).tap()   // aimed at the shut stack; on the open page it would be one step from the start
            wait("loss", "0", exact: true, 1.5); wait("angle", "180", exact: true)
            Thread.sleep(forTimeInterval: 0.6)
            XCTAssertEqual(f.probe("me"), "1,0", "no step"); XCTAssertEqual(f.probe("her"), "0,2")
            XCTAssertTrue(f.probe("toast").contains("压住了你"), f.probe("toast"))

            die()
            app.buttons["undo"].tap()
            wait("loss", "0", exact: true, 2); wait("angle", "180", exact: true); wait("me", "0,0", exact: true); wait("said", "已撤销")
            app.buttons["restart"].tap(); wait("me", "1,0", exact: true)

            die()
            app.buttons["restart"].tap()
            wait("loss", "0", exact: true, 2); wait("angle", "180", exact: true); wait("me", "1,0", exact: true); wait("her", "0,2", exact: true)
            wait("said", "已重新开始")
            XCTAssertTrue(app.buttons["hint"].isEnabled, "the 「?」 comes all the same")

            // a finger that starts to drag meanwhile has the page, laid flat
            die()
            f.point(0.30).press(forDuration: 0.02, thenDragTo: f.point(0.80), withVelocity: 150, thenHoldForDuration: 0.2)
            XCTAssertEqual(f.probe("loss"), "0"); XCTAssertNotEqual(f.probe("angle"), "180"); wait("me", "1,0", exact: true)
            app.terminate()
        }
    }

    /// Glue carries a stone into the only way: the board is lost for good. Said as the book opens on it, not on the press; the 「?」 leads back.
    func testABoardLostForGoodIsToldAsTheBookOpens() {
        launch(".gS..gx.|..gx.x..|..x..xGg", ["-hintAfter", "1"])
        app.buttons["fold.close"].tap()
        wait("said", "合上"); Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(f.probe("stuck"), "0")   // the voice may say 「有的路断了」 of any fold that leaves you less room, as in every volume
        app.buttons["fold.open"].tap()
        wait("stuck", "1", exact: true); wait("said", "有的路断了")
        shot("lost-for-good")
        app.buttons["hint"].tap()
        XCTAssertTrue(app.buttons["guide.back"].waitForExistence(timeout: 5)); shot("lost-way-back")
        app.buttons["guide.back"].tap()
        wait("stuck", "0", exact: true); wait("angle", "180", exact: true); wait("me", "2,0", exact: true)
        app.buttons["hint"].tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.buttons["guide.back"].exists); XCTAssertNotEqual(f.probe("toast"), "", "the next step")
    }

    /// 「有的路断了」 waits for 「书打开了」 to be heard: started over meanwhile, it is not said of the new board.
    func testTheBrokenRoadIsNotSaidOfTheNextBoard() {
        launch(".gS..gx.|..gx.x..|..x..xGg")
        app.buttons["fold.close"].tap(); wait("said", "合上"); Thread.sleep(forTimeInterval: 1)
        app.buttons["fold.open"].tap(); wait("stuck", "1", exact: true)
        app.buttons["restart"].tap()
        wait("said", "已重新开始"); wait("stuck", "0", exact: true)
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(f.probe("said").contains("有的路断了"), f.probe("said"))
    }

    /// The page is still closing when a finger brushes it: it goes on to shut. A real drag that cuts the turn short stays where it is
    /// let go, and its undo gives back the shut book, not the angle the finger caught the page at.
    func testTouchingATurningPage() {
        launch("........|.S.....G|........", ["-hingeSlow", "12"])
        app.buttons["fold.close"].tap()
        usleep(700_000)
        let y = 0.5
        f.point(y).press(forDuration: 0.02, thenDragTo: f.point(y + 0.012), withVelocity: 200, thenHoldForDuration: 0)
        wait("angle", "0", exact: true, 14)
        app.buttons["fold.open"].tap()
        usleep(900_000)
        f.point(0.75).press(forDuration: 0.02, thenDragTo: f.point(0.60), withVelocity: 400, thenHoldForDuration: 0.2)
        app.buttons["undo"].tap()
        wait("angle", "180", exact: true, 14)
        app.buttons["undo"].tap()
        wait("angle", "0", exact: true, 14)
    }

    /// 3-3 `press`, where shutting the book at once crushes you: caught on its way and held, the page stays where it is let go, as it always
    /// has. Caught and pulled open, the undo goes back to the open book and does not send the page down on you again.
    func testACaughtPageStaysAndUndoIsSafe() {
        launch(nil, ["-hingeSlow", "20"])
        let start = f.probe("me")
        // caught within the last few degrees the page falls shut, as from any drag: on a slow machine, begin again and be quicker
        var held = ""
        for pause: UInt32 in [900_000, 600_000, 300_000] {
            app.buttons["fold.close"].tap()
            usleep(pause)
            f.point(0.5).press(forDuration: 0.6, thenDragTo: f.point(0.52), withVelocity: 200, thenHoldForDuration: 1)
            Thread.sleep(forTimeInterval: 1)
            held = f.probe("angle")
            if (Int(held) ?? 0) > 20 { break }
            app.buttons["restart"].tap()
            wait("angle", "180", exact: true, 40)
        }
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(f.probe("angle"), held, "it stays"); XCTAssertNotEqual(held, "0"); XCTAssertNotEqual(held, "180")
        XCTAssertEqual(f.probe("me"), start); XCTAssertFalse(f.probe("said").contains("压住了你"), f.probe("said"))
        app.buttons["restart"].tap()
        wait("angle", "180", exact: true, 40)

        app.buttons["fold.close"].tap()
        usleep(900_000)
        f.point(0.6).press(forDuration: 0.05, thenDragTo: f.point(0.25), withVelocity: 400, thenHoldForDuration: 0.3)
        wait("angle", "180", exact: true, 40)
        app.buttons["undo"].tap()
        for _ in 0..<12 { XCTAssertEqual(f.probe("angle"), "180", "the close is not taken up again"); usleep(300_000) }
        XCTAssertEqual(f.probe("me"), start); XCTAssertFalse(f.probe("said").contains("压住了你"), f.probe("said"))
    }

    /// A walk cut short by a fold: what she did on it is said with the fold, not kept for the next walk.
    func testAWalkCutShortIsStillTold() {
        // a long way round, so the walk is still going when the button is pressed
        launch("S.......|___.....|........|.___....|.......G")
        f.tile(3, 4).tap(); app.buttons["fold.close"].tap()
        wait("angle", "0", exact: true); wait("said", "合上")
        XCTAssertNotEqual(f.probe("me"), "0,0", "on the way"); XCTAssertNotEqual(f.probe("me"), "3,4", "still on the way when the page shut")
        let said = f.probe("said")
        guard let her = said.range(of: "她走到"), let shut = said.range(of: "合上") else { return XCTFail(said) }
        XCTAssertLessThan(her.lowerBound, shut.lowerBound, "the walk first, then the fold: \(said)")
    }
}
