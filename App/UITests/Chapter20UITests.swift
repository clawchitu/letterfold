import XCTest

/// Vol. 5 chapter 20 「寄」 (levels 114–120), as Chapter19UITests plays its own: every letter from start to finish by ReplyPlan.swift, so a level
/// can be swapped without a word changed here; the last one goes on to the letter that ends the volume, and to its page of the map with all
/// four chapters delivered. Then some of them again in high contrast, with Reduce Motion, at the largest text and on the Duo's inner display.
/// Her on the third page, on boards that stay put, is in HerSendUITests. Shots: TEST_RUNNER_LF_SHOTS=/dir, one an act with TEST_RUNNER_LF_EVERY=1.
final class Chapter20UITests: ReplyUITests {
    static let letters = plans.filter { $0.chapter == 20 }
    /// Every letter before 20-7 delivered: volume five is on the map.
    static let allButTheLast = ["-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river,turn17,ride17,shut17,over17,kept17,"
        + (Chapter18UITests.letters + Chapter19UITests.letters + letters.dropLast()).map(\.id).joined(separator: ",") + ")"]

    private func start(_ p: Plan, inner: Bool = false, _ extra: [String] = [], reset: Bool = true) {
        launch(p.n, inner: inner, extra, reset: reset)
        titled("20-\(p.n - Self.letters[0].n + 1) ")
    }
    func testEveryLetterButTheLast() {
        XCTAssertEqual(Self.letters.count, 7)
        for p in Self.letters.dropLast() {
            start(p, reset: p.id == Self.letters[0].id); shot("\(p.id)-start")
            play(p.id, p.acts); shot("\(p.id)-won")
            app.terminate()
        }
    }

    /// Without the buttons 「读信」 and 「下一关」 stand where 「第三页」 and 「翻」 (6-1) were: whole, in one line, off the two of them, and it takes a tap in its middle.
    func testTheNextButtonInANarrowFooter() {
        let last = Self.letters[6]
        for lang in ["zh-Hans", "en"] {
            launch(last.n, Self.allButTheLast + ["-set.lang", lang], buttons: false)
            let room = boardRoom(); play(last.id, last.acts); XCTAssertEqual(boardRoom(), room, "the win moves no board")
            nextIsWhole("\(last.id)-\(lang)", wider: lang == "en" ? 200 : 130); XCTAssertTrue(app.buttons["letter.next"].waitForExistence(timeout: 5), "to the letter")
            app.terminate()
            guard lang == "zh-Hans" else { continue }   // `play` reads the fold's value in Chinese
            launch(36, ["-set.lang", lang], buttons: false)
            let table = boardRoom(); play("turn", level("turn")); XCTAssertEqual(boardRoom(), table, "the win moves no board")
            nextIsWhole("turn-\(lang)")
            let name = app.descendants(matching: .any).matching(identifier: "level.name").firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 5) && name.label.contains("6-2"), "to the next letter: \(name.label)")
            app.terminate()
        }
    }
    /// The same end with the sound's caption: `play` sees that the button is over neither of them.
    func testTheNextButtonUnderTheCaption() {
        let last = Self.letters[6]
        launch(last.n, Self.allButTheLast + ["-set.sound", "YES"], buttons: false)
        play(last.id, last.acts); nextIsWhole("\(last.id)-sound"); XCTAssertTrue(app.buttons["letter.next"].waitForExistence(timeout: 5), "to the letter")
    }
    /// The room the book is laid out in: a footer that grew or shrank with the win would change it.
    private func boardRoom() -> CGRect {
        let book = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "书页：", "Book: columns")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 5)); return book.frame
    }
    private func nextIsWhole(_ what: String, wider: CGFloat = 130) {
        let next = app.buttons["win.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 8), what)
        Thread.sleep(forTimeInterval: 0.8); shot("next-\(what)")
        XCTAssertGreaterThan(next.frame.width, wider, what); XCTAssertLessThan(next.frame.height, 60, what); XCTAssertTrue(next.isHittable, what)
        XCTAssertLessThan(next.frame.maxY, app.frame.maxY - 20, what)
        next.tap(); XCTAssertTrue(next.waitForNonExistence(timeout: 5), "\(what): the tap leads on")
    }

    /// The end of volume five: the last letter won, the reply from both banks, 「卷五《回信》完。」, and its page of the map, all four chapters sealed.
    func testTheEndOfTheVolume() {
        let last = Self.letters[6]
        start(last, Self.allButTheLast)
        shot("\(last.id)-start")
        play(last.id, last.acts)
        XCTAssertEqual(f.phys(), 0, "won shut, it stays shut")
        shot("\(last.id)-won")
        app.buttons["win.next"].tap()
        let end = app.descendants(matching: .any)["letter.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.8)
        XCTAssertTrue(end.label.contains("卷五《回信》完"), "the letter closes the volume: \(end.label)")
        XCTAssertTrue(app.descendants(matching: .any)["letter.card"].label.contains("两岸"), "signed by both banks")
        letter(20)
        let title = app.descendants(matching: .any)["map.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 6), "back on the map")
        XCTAssertEqual(title.label, "回信")
        Thread.sleep(forTimeInterval: 1)
        shot("map-after-vol5")
        for n in 17...20 { XCTAssertTrue((app.buttons["chapter-\(n)"].value as? String ?? "").contains("已送达"), "\(n): \(app.buttons["chapter-\(n)"].value ?? "")") }
        XCTAssertFalse(app.descendants(matching: .any)["chapter-21"].exists)
        // the contents say what each took: the folds of the solution, which are par
        app.buttons["chapter-20"].tap()
        let row = app.descendants(matching: .any)["contents.row.20-7"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue((row.value as? String ?? "").contains("折 \(last.folds)，标准 \(last.folds)"), "\(row.value ?? "")")
        shot("contents-20")

        // the book put down and taken up again: all of it is still delivered, and the count kept
        app.terminate()
        launch(last.n, reset: false)
        app.buttons["nav.book"].tap()
        let map = app.buttons["chapter-20"]
        XCTAssertTrue(map.waitForExistence(timeout: 6))
        for n in 17...20 { XCTAssertTrue((app.buttons["chapter-\(n)"].value as? String ?? "").contains("已送达"), "\(n) after a relaunch") }
        map.tap(); XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue((row.value as? String ?? "").contains("折 \(last.folds)，标准 \(last.folds)"), "\(row.value ?? "")")
    }

    /// Out to the map while the last letter is still arriving, and back in: it is delivered, and the level begins as any other.
    func testLeavingWhileTheLastLetterArrives() {
        let last = Self.letters[6]
        start(last, Self.allButTheLast); run(last.id, last.acts)
        until("aha", "1"); app.buttons["nav.book"].tap()
        let map = app.buttons["chapter-20"]
        XCTAssertTrue(map.waitForExistence(timeout: 6))
        XCTAssertTrue((map.value as? String ?? "").contains("已送达"), "\(map.value ?? "")")
        map.tap()
        let row = app.descendants(matching: .any)["contents.row.20-7"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue((row.value as? String ?? "").contains("折 \(last.folds)"), "\(row.value ?? "")")
        row.tap()
        XCTAssertTrue(fold.waitForExistence(timeout: 8)); Thread.sleep(forTimeInterval: 1.5)
        until("aha", "0"); XCTAssertEqual(f.phys(), 180); XCTAssertFalse(app.buttons["win.next"].exists)
        play("\(last.id)-again", last.acts)
    }

    func testHighContrast() {
        for p in [Self.letters[0], Self.letters[5]] { start(p, ["-highContrast", "YES"]); shot("\(p.id)-hc-start"); play("\(p.id)-hc", p.acts); app.terminate() }
    }

    /// The side-on turn.
    func testInnerDisplay() {
        for p in [Self.letters[0], Self.letters[3]] { start(p, inner: true); play("\(p.id)-inner", p.acts); app.terminate() }
    }

    func testReduceMotionAndLargestText() {
        start(Self.letters[6], ["-reduceMotion", "YES"]); play("\(Self.letters[6].id)-rm", Self.letters[6].acts); app.terminate()
        start(Self.letters[0], ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        // the three pages are longer than the room left: the nearest rows lie under the buttons until two fingers scroll the book, which
        // XCUITest cannot do. So you walk by 「走」, as whoever has one finger would; the folds are drags as ever.
        let id = "\(Self.letters[0].id)-ax"; shot(id)
        press("right", 0, 1, her: (11, 1), id); press("up", 1, 1, her: (10, 1), id); press("left", 1, 0, her: (10, 0), id)
        run(id, [.foldThird(her: (5, 0))]); shot("\(id)-folded")
        press("up", 2, 0, her: (5, 0), id)
        play(id, [.lastShut]); shot("\(id)-won")
    }

    /// The chapter's title page and its first letter, in the four languages.
    func testOpenerInFourLanguages() {
        for (lang, name) in [("zh-Hans", "寄"), ("en", "Send"), ("ja", "寄"), ("ko", "부침")] {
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
            shot("near20-\(lang)")
            app.terminate()
        }
    }
}
