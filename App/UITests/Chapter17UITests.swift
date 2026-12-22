import XCTest

/// Vol. 5 chapter 17 「应」 (levels 97–101): every letter from start to finish with real one-finger drags and real taps, both figures
/// checked after every step against levels.json's solution; the last one goes on to the chapter's letter and the map. Then a death of
/// each, undo and restart; the Duo's inner layout; high contrast. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class Chapter17UITests: ReplyUITests {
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
        shutBook()
        expect("me", 4, 3, "home"); expect("her", 1, 0, "home")
        let said = f.probe("said")
        XCTAssertTrue(said.contains("压住了你") || said.contains("掉了下去"), said)
        app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.phys(), leaning, accuracy: 1); expect("me", 1, 3, "undone"); expect("her", 1, 0, "undone")
        app.terminate()

        launch(98, ["-hingeSlow", "4"])   // the death stays on screen four times as long: time for a picture
        shutBook()
        until("loss", "1"); XCTAssertTrue(f.probe("toast").contains("石头压住了她"), f.probe("toast")); XCTAssertEqual(f.phys(), 0)
        shot("ride17-her-death")
        until("said", "石头压住了她"); expect("me", 4, 0, "home"); expect("her", 0, 3, "home"); XCTAssertEqual(f.phys(), 180)
        app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(f.phys(), 180)
        f.walk(5, 0, wait: 0.6); f.walk(6, 0, wait: 0.6); f.walk(5, 0, wait: 0.6); expect("her", 1, 3, "ride17")
        app.buttons["restart"].tap()
        until("said", "已重新开始"); expect("me", 4, 0, "restarted"); expect("her", 0, 3, "restarted")
    }

    /// The side-on turn (the Duo's inner display): shut17 steps on the lifted page while it leans, over17 under it.
    func testInnerDisplay() {
        launch(99, inner: true); play("shut17-inner", Self.levels[2].acts, shots: [6]); app.terminate()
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
}
