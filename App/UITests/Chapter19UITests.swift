import XCTest

/// Vol. 5 chapter 19 「封」 (levels 107–113), as Chapter18UITests plays its own: every letter from start to finish by ReplyPlan.swift, so a level
/// can be swapped without a word changed here; the last one goes on to the chapter's letter and the map. Then some of them again in high
/// contrast, with Reduce Motion, at the largest text and on the Duo's inner display. The wax on boards that stay put is in HerWaxUITests.
/// Shots: TEST_RUNNER_LF_SHOTS=/dir, one an act with TEST_RUNNER_LF_EVERY=1.
final class Chapter19UITests: ReplyUITests {
    static let letters = plans.filter { $0.chapter == 19 }

    private func start(_ p: Plan, inner: Bool = false, _ extra: [String] = [], reset: Bool = true) {
        launch(p.n, inner: inner, extra, reset: reset)
        titled("19-\(p.n - Self.letters[0].n + 1) ")
    }
    func testEveryLetterToTheEnd() {
        XCTAssertEqual(Self.letters.count, 7)
        for p in Self.letters.dropLast() {
            start(p, reset: p.id == Self.letters[0].id); shot("\(p.id)-start")
            play(p.id, p.acts); shot("\(p.id)-won")
            app.terminate()
        }
        let last = Self.letters[6], before = (Chapter18UITests.letters + Self.letters.dropLast()).map(\.id).joined(separator: ",")
        start(last, ["-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river,turn17,ride17,shut17,over17,kept17,\(before))"], reset: false)
        shot("\(last.id)-start")
        play(last.id, last.acts); shot("\(last.id)-won")
        app.buttons["win.next"].tap()
        letter(19)
        let title = app.descendants(matching: .any)["map.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 6), "back on the map")
        XCTAssertEqual(title.label, "回信")
        shot("map-after-19")
        // the contents say what each took: the folds of the solution, which are par
        app.buttons["chapter-19"].tap()
        for (k, p) in Self.letters.enumerated() {
            let row = app.descendants(matching: .any)["contents.row.19-\(k + 1)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), p.id)
            tookFolds(row, p)
        }
        shot("contents-19")
    }

    /// 19-1 by the buttons alone, no finger on the page or a square: a fold is one press, so the contents say par exactly.
    func testTheFirstLetterByButtonsAlone() {
        let p = Self.letters[0]
        start(p, ["-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river,turn17,ride17,shut17,over17,kept17,\(Chapter18UITests.letters.map(\.id).joined(separator: ",")))"])
        press("down", 2, 0, her: (7, 1), "1"); press("right", 2, 1, her: (7, 1), "2")
        app.buttons["fold.close"].tap(); until("toast", "蜡封住了"); XCTAssertEqual(f.phys(), 0)
        press("up", 3, 1, her: (7, 1), "3")
        app.buttons["fold.lean"].tap(); Thread.sleep(forTimeInterval: 1.5); XCTAssertEqual(f.phys(), 45)
        press("up", 4, 1, her: (6, 1), "4, over the wax")
        app.buttons["walk.tab"].tap(); XCTAssertTrue(app.buttons["step.up"].waitForExistence(timeout: 3)); app.buttons["step.up"].tap()
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8)); shot("\(p.id)-buttons-won")
        app.terminate()
        launch(p.n, reset: false)
        app.buttons["nav.book"].tap()
        let map = app.buttons["chapter-19"]
        XCTAssertTrue(map.waitForExistence(timeout: 6)); map.tap()
        let row = app.descendants(matching: .any)["contents.row.19-1"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue((row.value as? String ?? "").contains("折 \(p.folds)，标准 \(p.folds)"), "\(row.value ?? "")")
    }

    func testHighContrast() {
        for p in [Self.letters[0], Self.letters[2]] { start(p, ["-highContrast", "YES"]); shot("\(p.id)-hc-start"); play("\(p.id)-hc", p.acts); app.terminate() }
    }

    /// The side-on turn.
    func testInnerDisplay() {
        for p in [Self.letters[0], Self.letters[3]] { start(p, inner: true); play("\(p.id)-inner", p.acts); app.terminate() }
    }

    func testReduceMotionAndLargestText() {
        start(Self.letters[6], ["-reduceMotion", "YES"]); play("\(Self.letters[6].id)-rm", Self.letters[6].acts); app.terminate()
        start(Self.letters[0], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        f.grip = (0.52, 0.79)
        shot("\(Self.letters[0].id)-ax"); play("\(Self.letters[0].id)-ax", Self.letters[0].acts)
    }

    /// The chapter's title page and its first letter, in the four languages.
    func testOpenerInFourLanguages() {
        for (lang, name) in [("zh-Hans", "封"), ("en", "Seal"), ("ja", "封"), ("ko", "봉인")] {
            app = XCUIApplication()
            app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-openerHold", "YES", "-startLevel", "\(Self.letters[0].n)", "-AppleLanguages", "(\(lang))"]
            app.launchQuietly()
            let opener = app.descendants(matching: .any)["chapter.opener"]
            XCTAssertTrue(opener.waitForExistence(timeout: 8), lang)
            XCTAssertTrue(opener.label.contains(name), opener.label)
            Thread.sleep(forTimeInterval: 1.6)
            shot("opener-\(lang)")
            opener.tap()
            XCTAssertTrue(opener.waitForNonExistence(timeout: 4), "\(lang): a tap leaves it")
            XCTAssertTrue(fold.waitForExistence(timeout: 6))
            Thread.sleep(forTimeInterval: 1)
            shot("wax19-\(lang)")
            app.terminate()
        }
    }
}
