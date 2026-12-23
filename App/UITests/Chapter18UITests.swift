import XCTest

/// Vol. 5 chapter 18 「渡」 (levels 102–106): every letter from start to finish with real one-finger drags and real taps, by ReplyPlan.swift,
/// so a level can be swapped without a word changed here; the last one goes on to the chapter's letter and the map. Then the letters with
/// ice or a ride again in high contrast, with Reduce Motion, at the largest text and on the Duo's inner display. What the hinge does to
/// her on boards that stay put is in HerFerryUITests. Shots: TEST_RUNNER_LF_SHOTS=/dir, one an act with TEST_RUNNER_LF_EVERY=1.
final class Chapter18UITests: ReplyUITests {
    static let letters = plans.filter { $0.chapter == 18 }

    private func start(_ p: Plan, inner: Bool = false, _ extra: [String] = [], reset: Bool = true) {
        // a lean that takes several drags rests once, where it lands (the ice of 18-5)
        launch(p.n, inner: inner, ["-restDelay", "2.5"] + extra, reset: reset)
        restWait = 2.7
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].label.contains("18-\(p.n - Self.letters[0].n + 1)"))
    }
    func testEveryLetterToTheEnd() {
        XCTAssertEqual(Self.letters.count, 5)
        for p in Self.letters.dropLast() {
            start(p, reset: p.id == Self.letters[0].id); shot("\(p.id)-start")
            play(p.id, p.acts); shot("\(p.id)-won")
            app.terminate()
        }
        let last = Self.letters[4], before = Self.letters.dropLast().map(\.id).joined(separator: ",")
        start(last, ["-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river,turn17,ride17,shut17,over17,kept17,\(before))"], reset: false)
        shot("\(last.id)-start")
        play(last.id, last.acts); shot("\(last.id)-won")
        app.buttons["win.next"].tap()
        letter(18)
        let title = app.descendants(matching: .any)["map.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 6), "back on the map")
        XCTAssertEqual(title.label, "回信")
        shot("map-after-18")
        // the contents say what each took: the folds of the solution, which are par
        app.buttons["chapter-18"].tap()
        for (k, p) in Self.letters.enumerated() {
            let row = app.descendants(matching: .any)["contents.row.18-\(k + 1)"]
            XCTAssertTrue(row.waitForExistence(timeout: 5), p.id)
            XCTAssertTrue((row.value as? String ?? "").contains("折 \(p.folds)，标准 \(p.folds)"), "\(p.id): \(row.value ?? "")")
        }
        shot("contents-18")
    }

    func testHighContrast() {
        for p in [Self.letters[0], Self.letters[4]] { start(p, ["-highContrast", "YES"]); shot("\(p.id)-hc-start"); play("\(p.id)-hc", p.acts); app.terminate() }
    }

    /// The side-on turn.
    func testInnerDisplay() {
        for p in [Self.letters[0], Self.letters[3], Self.letters[4]] { start(p, inner: true); play("\(p.id)-inner", p.acts); app.terminate() }
    }

    func testReduceMotionAndLargestText() {
        start(Self.letters[4], ["-reduceMotion", "YES"]); play("\(Self.letters[4].id)-rm", Self.letters[4].acts); app.terminate()
        start(Self.letters[0], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        f.grip = (0.52, 0.79)
        shot("\(Self.letters[0].id)-ax"); play("\(Self.letters[0].id)-ax", Self.letters[0].acts)
    }

    /// The chapter's title page and its first letter, in the four languages.
    func testOpenerInFourLanguages() {
        for (lang, name) in [("zh-Hans", "渡"), ("en", "Ferry"), ("ja", "渡"), ("ko", "건너")] {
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
            shot("ferry18-\(lang)")
            app.terminate()
        }
    }
}
