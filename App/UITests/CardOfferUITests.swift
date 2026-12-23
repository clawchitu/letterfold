import XCTest

/// 1.1.2 (docs/xmas-1.1.1.md 「1.1.2」): in season the blue card comes out of the cover by itself, once a year. These launch with the
/// default behaviour on; every other test turns it off (`launchQuietly`).
final class CardOfferUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { app?.terminate() }
    private var app: XCUIApplication!

    /// `fresh`: nothing played or seen before, on a phone that had an older version. Otherwise as the last launch left it.
    private func launch(_ today: String = "2026-12-22", fresh: Bool = false, lang: String = "en", _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-today", today, "-noOpener", "YES", "-noSlips", "YES", "-set.music", "NO", "-probe", "YES", "-AppleLanguages", "(\(lang))", "-AppleLocale", lang]
            + (fresh ? ["-resetProgress", "YES", "-resetCard", "YES", "-newInstall", "NO"] : []) + extra
        app.launch()
    }
    private func launch(_ extra: [String]) { launch("2026-12-22", extra) }
    private var words: XCUIElement { app.descendants(matching: .any)["offer.words"] }
    private var later: XCUIElement { app.buttons["offer.later"] }
    private var card: XCUIElement { app.descendants(matching: .any)["offer.card"] }
    private var begin: XCUIElement { app.buttons["cover.begin"] }
    private var pocket: XCUIElement { app.buttons["cover.card"] }
    private var level: XCUIElement { app.buttons["card.fold"] }
    private var back: XCUIElement { app.buttons["card.back"] }

    /// How far the offer is ("coming", "answers"), nil when it is not there.
    private var state: String? { let p = app.descendants(matching: .any)["offer.probe"]; return p.exists ? (try? p.snapshot())?.value as? String : nil }
    private func touch(_ e: XCUIElement) { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
    private func comes(_ why: String = "it comes out by itself", line: UInt = #line) { until(why, 14, line: line) { self.state == "answers" } }
    private func staysAway(_ why: String, line: UInt = #line) {
        XCTAssertTrue(begin.waitForExistence(timeout: 10), why, line: line)
        until(why, 6, line: line) { self.state == nil }   // it may just be on its way back
        let end = Date().addingTimeInterval(4)
        while Date() < end { XCTAssertNil(state, why, line: line); usleep(200_000) }
        XCTAssertTrue(begin.isHittable, why, line: line)
    }
    private func until(_ what: String, _ seconds: Double = 8, line: UInt = #line, _ ok: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { if ok() { return }; usleep(100_000) }
        XCTFail(what, line: line)
    }
    /// The card has started out of the fold: the cover no longer answers.
    private func underWay() { XCTAssertTrue(begin.waitForExistence(timeout: 10)); until("under way", 12) { self.state == "coming" } }
    private func keep(_ name: String) {
        let s = XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: s); a.name = name; a.lifetime = .keepAlways; add(a)
        if let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty {
            try? s.pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
        }
    }

    // MARK: once, by itself

    /// Updated, not one level solved: it comes, greets, and opens the first level; 「书」 leads to the cover; never again this season.
    func testItComesOutOnceAndOpensTheFirstLevel() {
        launch(fresh: true)
        comes()
        XCTAssertEqual(words.label, "Merry Christmas.\n" + words.label.split(separator: "\n").dropFirst().joined(separator: "\n"))
        XCTAssertEqual(words.label.split(separator: "\n").count, 4, "the greeting and the three lines")
        XCTAssertFalse(begin.isHittable, "the cover is out of reach under it")
        XCTAssertTrue(level.waitForExistence(timeout: 12), "it opens by itself, on a level")
        XCTAssertFalse(app.buttons["card.open"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].label.contains("1"))
        sleep(1); back.tap()
        staysAway("back on the cover")
        app.terminate(); launch()
        staysAway("opened again")
        // whoever opens it from the fold still begins with its cover
        pocket.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6))
    }

    func testWithTheBookUnderWay() {
        launch(fresh: true, ["-fold.doneIDs", "(bridge,facing)"])
        comes()
        XCTAssertTrue(level.waitForExistence(timeout: 12))
    }

    func testNotNowTucksItBack() {
        launch(fresh: true, ["-offerPace", "2"])
        comes(); touch(later)
        staysAway("put away")
        XCTAssertTrue(pocket.isHittable)
        app.terminate(); launch()
        staysAway("opened again")
        pocket.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6), "the card in the fold opens on its cover"); sleep(1)
        back.tap()
        staysAway("back from it")
        begin.tap()
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].waitForExistence(timeout: 6), "the cover does what it did")
    }

    func testWhoeverPlayedItIsLeftAlone() {
        launch(fresh: true, ["-fold.xmas.solved", "(\"xmas.1\")", "-fold.doneIDs", "(bridge)"])
        staysAway("played")
        XCTAssertTrue(pocket.isHittable)
    }

    // MARK: a new install

    /// The first opening is the book's; the second one brings the card, solved anything or not.
    func testANewInstallBeginsWithTheBook() {
        launch(["-newInstall", "YES"])
        staysAway("the first opening")
        XCUIDevice.shared.press(.home); sleep(1); app.activate()
        staysAway("still the first opening")
        app.terminate(); launch()
        comes("the second opening")
    }

    func testANewInstallAfterTheFirstLevel() {
        launch(["-newInstall", "YES"])
        XCTAssertTrue(begin.waitForExistence(timeout: 10)); sleep(2)
        begin.tap()
        XCTAssertTrue(app.descendants(matching: .any)["level.name"].waitForExistence(timeout: 6), "straight into 1-1")
        app.terminate(); launch(["-fold.doneIDs", "(bridge)"])
        comes("the second opening")
    }

    func testANewInstallMayOpenTheCardAtOnce() {
        launch(["-newInstall", "YES"])
        XCTAssertTrue(pocket.waitForExistence(timeout: 10)); pocket.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6))
        app.terminate(); launch()
        staysAway("it has been opened this season")
    }

    /// Installed in June, opened then: in December it is not the first opening any more.
    func testInstalledOutOfSeason() {
        launch("2026-06-10", ["-newInstall", "YES"])
        staysAway("June"); XCTAssertFalse(pocket.exists)
        app.terminate(); launch("2026-12-01")
        comes("December")
    }

    // MARK: the calendar

    func testOnceASeason() {
        launch("2026-12-30", fresh: true)
        comes(); XCTAssertTrue(words.label.hasPrefix("Happy Holidays.")); touch(later)
        staysAway("put away")
        for (day, there) in [("2027-01-03", false), ("2027-01-07", false), ("2027-12-01", true)] {
            app.terminate(); launch(day)
            if there { comes(day) } else { staysAway(day); XCTAssertEqual(pocket.exists, day == "2027-01-03", day) }
        }
    }

    func testTheGreetingFollowsTheDate() {
        for (day, text) in [("2026-12-25", "圣诞快乐。"), ("2026-12-26", "节日快乐。"), ("2027-01-06", "节日快乐。")] {
            launch(day, fresh: true, lang: "zh-Hans"); comes()
            XCTAssertTrue(words.label.hasPrefix(text), words.label)
            sleep(2); keep("offer-zh-\(day)"); app.terminate()
        }
    }

    // MARK: interrupted

    func testKilledBeforeTheGreetingItStartsOver() {
        launch(fresh: true, ["-offerPace", "5"])
        underWay(); app.terminate()
        launch(); comes("not seen yet")
        app.terminate(); launch()
        staysAway("seen, though it never opened")
    }

    func testLeavingTheAppBeforeTheGreeting() {
        launch(fresh: true, ["-offerPace", "4"])
        underWay()
        XCUIDevice.shared.press(.home); sleep(1); app.activate()
        until("the card is back in the fold", 3) { self.state == nil }
        comes("from the beginning")
    }

    /// It never opens while nobody is looking.
    func testLeavingTheAppWhileItWaits() {
        launch(fresh: true, ["-offerPace", "2"])
        comes(); XCUIDevice.shared.press(.home); sleep(12); app.activate()
        until("it waited", 2) { self.state == "answers" }; XCTAssertFalse(level.exists)
        XCTAssertTrue(level.waitForExistence(timeout: 12), "then it opens")
    }

    func testLeavingTheAppOnTheWayBack() {
        launch(fresh: true, ["-offerPace", "4"])
        comes(); touch(later); XCUIDevice.shared.press(.home); sleep(2); app.activate()
        staysAway("put away"); XCTAssertFalse(level.exists); XCTAssertTrue(pocket.isHittable)
        pocket.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6), "nothing is stuck")
    }

    // MARK: touches

    /// A tap on the way is a skip, even where 「先不玩」 will be; then a tap on the card opens it at once, and one beside it does nothing.
    func testATapOnTheWaySkips() {
        launch(fresh: true, ["-offerPace", "5"])
        underWay()
        let there = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.94))
        there.tap()
        until("everything at once", 5) { self.state == "answers" }
        XCTAssertTrue(later.exists, "not put away"); XCTAssertFalse(level.exists, "and not opened")
        XCTAssertTrue(later.frame.contains(there.screenPoint), "the tap was where 「Not now」 is")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).tap(); sleep(1)
        XCTAssertEqual(state, "answers", "beside the card: nothing"); XCTAssertFalse(level.exists)
        touch(card)
        XCTAssertTrue(level.waitForExistence(timeout: 4), "at once, not after the 15 s of this pace")
    }

    /// A burst of taps in the middle of the screen is one skip.
    func testTappingFastOnlySkips() {
        launch(fresh: true, ["-offerPace", "4"])
        underWay()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).doubleTap()
        until("everything at once", 5) { self.state == "answers" }
        sleep(2); XCTAssertEqual(state, "answers"); XCTAssertFalse(level.exists)
        touch(later); staysAway("put away")
    }

    func testATapOnTheWordsOpensIt() {
        launch(fresh: true, ["-offerPace", "4"])
        comes(); touch(words)
        XCTAssertTrue(level.waitForExistence(timeout: 4))
    }

    /// Whoever is already doing something is not interrupted; it comes the next time the cover lies still.
    func testBusyHands() {
        launch(fresh: true, ["-offerPace", "4", "-fold.doneIDs", "(bridge)"])
        XCTAssertTrue(app.buttons["cover.settings"].waitForExistence(timeout: 10)); app.buttons["cover.settings"].tap()
        sleep(5); XCTAssertNil(state)
        app.terminate(); launch(["-fold.doneIDs", "(bridge)"])
        comes("nothing was seen")
    }

    // MARK: every way of reading it

    func testReduceMotion() {
        launch(fresh: true, ["-reduceMotion", "YES"])
        comes(); keep("offer-rm"); touch(later)
        staysAway("put away"); XCTAssertTrue(pocket.isHittable)
        launch(fresh: true, ["-reduceMotion", "YES"])
        comes(); XCTAssertTrue(level.waitForExistence(timeout: 10))
    }

    /// With a screen reader nobody is carried off; the greeting and the poem, the card, 「先不玩」.
    func testScreenReader() {
        launch(fresh: true, ["-voiceOver", "YES"])
        comes(); sleep(9)
        XCTAssertEqual(state, "answers", "it waits"); XCTAssertFalse(level.exists)
        XCTAssertEqual(card.label, "A Christmas Card: Half a Tree"); XCTAssertEqual(card.value as? String, "Nothing to unlock")
        XCTAssertEqual(later.label, "Not now")
        touch(later)
        XCTAssertTrue(pocket.waitForExistence(timeout: 6)); XCTAssertEqual(pocket.value as? String, "Nothing to unlock")
    }

    func testSwitchControl() {
        launch(fresh: true, ["-switchControl", "YES"])
        comes(); sleep(9)
        XCTAssertEqual(state, "answers", "it waits"); XCTAssertFalse(level.exists)
        touch(later)
        staysAway("put away")
        app.terminate(); launch(fresh: true, ["-switchControl", "YES"])
        comes(); touch(card)
        XCTAssertTrue(level.waitForExistence(timeout: 6))
    }

    /// Four languages, the largest text, high contrast, a small screen, the Duo's inner display: all there, nothing over anything else.
    func testLayouts() {
        let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        var cases: [(String, String, [String])] = []
        for l in ["zh-Hans", "en", "ja", "ko"] {
            cases.append(("\(l)", l, [])); cases.append(("\(l)-ax5", l, ax5))
            cases.append(("\(l)-se", l, ["-stage", "320x568"])); cases.append(("\(l)-se-ax5", l, ["-stage", "320x568"] + ax5))
            cases.append(("\(l)-inner", l, ["-stage", "951x669"]))
        }
        cases.append(("zh-hc", "zh-Hans", ["-highContrast", "YES"])); cases.append(("en-hc-ax5", "en", ["-highContrast", "YES"] + ax5))
        cases.append(("en-xxxl", "en", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL", "-stage", "320x568"]))
        for (name, lang, args) in cases {
            launch(name.hasPrefix("ja") ? "2026-12-27" : "2026-12-22", fresh: true, lang: lang, args + ["-voiceOver", "YES"])
            comes(name); sleep(1); keep("offer-\(name)")
            let c = card.frame, w = words.frame, l = later.frame
            XCTAssertTrue(app.frame.contains(c) && app.frame.contains(w) && app.frame.contains(l), "\(name): \(c) \(w) \(l)")
            XCTAssertLessThanOrEqual(c.maxY, w.minY + 1, name); XCTAssertLessThanOrEqual(w.maxY, l.minY + 1, name)
            XCTAssertFalse(words.label.contains("xmas."), name)
            // (isHittable is false for all of a modal layer's elements at some sizes: a real touch is the test)
            touch(later); until("\(name): put away") { self.state == nil }
            app.terminate()
        }
    }

    // MARK: the map

    func testTheMapHasItForEverybodyInSeason() {
        let done = ["-screen", "map", "-fold.doneIDs", "(bridge)"]
        launch(fresh: true, done)
        let onMap = app.buttons["map.card"], go = app.buttons["map.continue"]
        XCTAssertTrue(onMap.waitForExistence(timeout: 10))
        XCTAssertEqual(onMap.label, "A Christmas Card: Half a Tree, Nothing to unlock")
        XCTAssertGreaterThan(onMap.frame.width, app.frame.width * 0.8, "the whole width")
        for _ in 0..<8 where onMap.frame.maxY > go.frame.minY { app.swipeUp() }
        sleep(1); keep("map-free")
        onMap.tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6), "on its cover, as from the fold")
        back.tap(); XCTAssertTrue(go.waitForExistence(timeout: 6))
        app.terminate()
        launch("2027-01-07", done); XCTAssertTrue(go.waitForExistence(timeout: 10)); XCTAssertFalse(onMap.exists, "out of season")
        app.terminate()
        launch(done + ["-fold.xmas.solved", "(\"xmas.1\")"]); XCTAssertTrue(onMap.waitForExistence(timeout: 10))
        XCTAssertEqual(onMap.label, "A Christmas Card: Half a Tree"); XCTAssertLessThan(onMap.frame.width, app.frame.width * 0.5)
    }

    /// Volume 5's page is the newest one, with no next page after its chapters: the card is at its end too, in season for everybody, in June
    /// for whoever has solved a card level.
    func testVolumeFivesPageHasItToo() {
        let done = ["-screen", "map", "-fold.doneIDs", "(\(Chapter16UITests.allButRiver),river)"]
        func atTheEnd(_ name: String) {
            let onMap = app.buttons["map.card"], go = app.buttons["map.continue"]
            XCTAssertTrue(app.buttons["chapter-17"].waitForExistence(timeout: 10), "volume 5's page")
            let chapter = (17...20).map { app.buttons["chapter-\($0)"] }.last { $0.exists }!   // the last one there is
            XCTAssertTrue(app.buttons["map.vol4"].exists, "volume 5's page")
            XCTAssertTrue(onMap.waitForExistence(timeout: 4), name)
            XCTAssertGreaterThan(onMap.frame.minY, chapter.frame.maxY, "after its chapters")
            for _ in 0..<8 where onMap.frame.maxY > go.frame.minY { app.swipeUp() }
            XCTAssertLessThanOrEqual(onMap.frame.maxY, go.frame.minY + 1, "clear of 「继续」")
            sleep(1); keep(name)
        }
        launch(fresh: true, done)
        atTheEnd("map-vol5-free")
        app.buttons["map.card"].tap()
        XCTAssertTrue(app.buttons["card.open"].waitForExistence(timeout: 6), "on its cover")
        back.tap(); XCTAssertTrue(app.buttons["chapter-17"].waitForExistence(timeout: 6), "back on volume 5's page")
        app.terminate()
        launch("2027-06-01", done + ["-fold.xmas.solved", "(\"xmas.1\")"])
        atTheEnd("map-vol5-played")
    }
}
