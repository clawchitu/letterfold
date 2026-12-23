import XCTest

/// Ch. 18's rules, on small boards of their own (HerUITests' way, on 17-1's slot): what the hinge does to her alone is seen, felt out of
/// the engine's events, and said once, when the page rests. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class HerFerryUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    override func setUp() { continueAfterFailure = false }

    func launch(_ rows: String, _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "97", "-levelMap", rows, "-levelReply", "YES",
                               "-buttonControl", "YES", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra
        app.launchQuietly()
        f = FoldDriver(app: app)
        XCTAssertTrue(f.fold.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.2)
    }
    func wait(_ key: String, _ want: String, exact: Bool = false, _ time: TimeInterval = 5, line: UInt = #line) {
        let until = Date().addingTimeInterval(time)
        while Date() < until { let v = f.probe(key); if exact ? v == want : v.contains(want) { return }; usleep(80_000) }
        XCTFail("\(key): \(f.probe(key)), not \(want)", line: line)
    }
    func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
    func shut() { f.drag(0.30, 0.86) }
    func open() { f.drag(0.78, 0.22) }

    /// The left lamp: the shadow lies on her page. She is drawn up there, steps onto it, and it carries her; you have not moved.
    func testHerShadowCarriesHer() {
        for hc in [false, true] {
            launch("x.....xx|_x...__G|...._.xx|S_x.....", ["-levelLamp", "L"] + (hc ? ["-highContrast", "YES"] : []))
            XCTAssertLessThanOrEqual(abs(f.creep(to: 30, tol: 3) - 30), 3)
            let her = app.descendants(matching: .any)["figure.her"]
            XCTAssertTrue(her.exists, "she is on the leaning page")
            f.walk(0, 2, wait: 0.6); f.walk(1, 2, wait: 0.6)
            wait("her", "6,1", exact: true); wait("said", "她走到第2行第7列")
            shot("ride-on\(hc ? "-hc" : "")")
            let before = her.frame.midY
            XCTAssertLessThanOrEqual(abs(f.creep(to: 50, tol: 3) - 50), 3)
            wait("her", "5,1", exact: true); wait("me", "1,2", exact: true)
            wait("said", "影子载着她滑到了第 6 列"); wait("toast", "影子载着她滑到了第 6 列")
            XCTAssertTrue(her.exists); XCTAssertNotEqual(her.frame.midY, before, accuracy: 4, "she is drawn where it took her")
            shot("ride-there\(hc ? "-hc" : "")")
            app.terminate()
        }
    }

    /// The crane's words say whose page it took her to.
    func testTheCraneTakesHerToYouOrAway() {
        launch(".S......|......Gh")
        f.walk(0, 0, wait: 0.6); wait("her", "7,1", exact: true)
        shut(); wait("her", "0,1", exact: true); wait("said", "鹤把她带到了你这页")
        launch(".....S..|......Gh")
        f.walk(4, 0, wait: 0.6); wait("her", "7,1", exact: true)
        shut(); wait("her", "0,1", exact: true); wait("said", "鹤把她带到了对页")
        XCTAssertFalse(f.probe("said").contains("你这页"), f.probe("said"))
        open(); wait("her", "0,1", exact: true)
    }

    /// The loose stone stops for her, and nothing is said of it when it is another's doing.
    func testSheIsABrake() {
        launch(".....r..|.S..G...")
        f.walk(1, 0, wait: 0.6); wait("her", "4,0", exact: true)
        XCTAssertFalse(f.probe("said").contains("松石"))
        shut(); wait("said", "松石停在了她跟前"); wait("toast", "松石停在了她跟前")
        XCTAssertEqual(f.probe("balls"), "1"); XCTAssertEqual(f.probe("said").components(separatedBy: "松石停在了她跟前").count, 2)
        launch(".....x.r|S...G...")
        f.walk(0, 0, wait: 0.6); wait("her", "4,0", exact: true)   // she is in its row, but the other stone is nearer to it
        shut(); wait("said", "合上"); XCTAssertEqual(f.probe("balls"), "1")
        XCTAssertFalse(f.probe("said").contains("她跟前"), f.probe("said"))
    }

    /// Two stacks that are paper on one page only: you change places. Said as the book opens, when it can be seen.
    func testYouChangeBanks() {
        launch(".S...G..|._..._..")
        shut()
        f.walk(1, 1, wait: 0.8); XCTAssertFalse(f.probe("said").contains("那岸"), f.probe("said"))
        open()
        wait("me", "6,1", exact: true); wait("her", "2,1", exact: true)
        wait("said", "她在你这岸了——你在她那岸"); wait("toast", "她在你这岸了——你在她那岸")
        XCTAssertFalse(f.probe("said").contains("她在你这页了"))
        // only you: now you are both on hers
        launch(".S...G..|._......")
        shut(); f.walk(1, 1, wait: 0.8); open()
        wait("me", "6,1", exact: true); wait("her", "5,1", exact: true); wait("said", "她在你这页了")
    }

    private let here = "她在你这页了"
    private func times(_ words: String, in key: String = "said") -> Int { f.probe(key).components(separatedBy: words).count - 1 }
    private func openAndRest() { open(); wait("angle", "180", exact: true); wait("said", "书已打开") }

    /// Shut, she walks onto your page: said as she comes, and not again as the book opens.
    func testSheComesToYourPageAndItIsSaidOnce() {
        launch(".S...G..|....._..")
        shut(); f.walk(1, 1, wait: 0.8)
        wait("her", "2,1", exact: true); wait("said", here); XCTAssertEqual(times(here), 1, f.probe("said"))
        openAndRest()
        XCTAssertEqual(times(here), 0, f.probe("said"))
        // the book opened while that walk goes on or just after it: once in all, with the walk or with the opening
        launch(".S...G..|....._..|........")
        shut(); f.walk(1, 2, wait: 0.05); openAndRest()
        wait("her", "2,2", exact: true); XCTAssertEqual(times(here, in: "heard"), 1, f.probe("heard"))
    }

    /// The crane takes you to her page: its words are about you, so that she is there is said too, once.
    func testTheCraneTakesYouToHer() {
        launch(".Sh.....|.....G..")
        f.walk(2, 0, wait: 0.6); shut(); wait("said", "鹤带你飞到了第6列"); wait("said", here); XCTAssertEqual(times(here), 1, f.probe("said"))
        openAndRest()
        XCTAssertEqual(times(here, in: "heard"), 1, f.probe("heard"))
    }

    /// A page that shuts, turns back before it has come to rest and shuts again: the death there is told whole, with the crane that had no
    /// landing the first time, or the one that took you along. (In one shut the crush comes before the crane.) Slowly, for the buttons.
    func testTheCraneIsToldWithTheDeath() {
        func until(_ what: String, _ ok: (Int) -> Bool, line: UInt = #line) {
            let end = Date().addingTimeInterval(15)
            while Date() < end { if let a = Int(f.probe("angle")), ok(a) { return }; usleep(40_000) }
            XCTFail("\(what): \(f.probe("angle"))", line: line)
        }
        for (rows, to, crane, death) in [(".h..G..r|._S_..._", (2, 0), "落点被占了，鹤飞不动", "压住了你"), ("._r..Ghr|hS.rr_..", (0, 1), "鹤带你飞到了第8列", "石头压住了她")] {
            launch(rows, ["-hingeSlow", "20"])
            f.walk(to.0, to.1, wait: 1)
            app.buttons["fold.close"].tap(); until("pressed", { $0 > 0 && $0 < 24 })
            app.buttons["fold.open"].tap(); until("past upright", { $0 > 95 && $0 < 175 })
            app.buttons["fold.close"].tap()
            wait("loss", "1", exact: true, 15); wait("said", death, 40)
            XCTAssertEqual(times(crane), 1, f.probe("said")); XCTAssertEqual(times("整关重来"), 1, f.probe("said"))
            app.terminate()
        }
    }

    /// A crane's words are enough: the book opens without saying it again. Taken off your page, she is on it once you have followed her there.
    func testAfterACraneTheOpeningSaysOnlyWhatIsNew() {
        launch(".S......|......Gh")
        f.walk(0, 0, wait: 0.6); shut(); wait("said", "鹤把她带到了你这页")
        openAndRest()
        XCTAssertEqual(times(here), 0, f.probe("said"))
        launch(".....S..|...._.Gh")
        f.walk(4, 0, wait: 0.6); shut(); wait("said", "鹤把她带到了对页"); XCTAssertEqual(times(here), 0)
        f.walk(3, 1, wait: 0.8); openAndRest()
        wait("me", "3,1", exact: true); wait("her", "0,1", exact: true)
        wait("said", here); XCTAssertEqual(times(here), 1, f.probe("said"))
    }

    /// A step taken back in the shut book: it still opens on the two of you changed over, and says so.
    func testAnUndoInTheShutBookKeepsWhereYouWere() {
        let over = "她在你这岸了——你在她那岸"
        launch(".S...G..|._..._..")
        shut(); f.walk(1, 1, wait: 0.8); f.walk(0, 1, wait: 0.8)
        app.buttons["undo"].tap(); wait("said", "已撤销"); wait("me", "6,1", exact: true); wait("her", "2,1", exact: true)
        openAndRest()
        wait("said", over); XCTAssertEqual(times(over), 1, f.probe("said"))
    }

    /// The page rests in the lamp and the ice under her is water: her death is seen there, and then the level lies as it began.
    func testTheRestMeltsUnderHer() {
        launch(".S......|.....G~.", ["-levelLamp", "L", "-hingeSlow", "4"])
        f.walk(0, 0, wait: 0.6); wait("her", "6,1", exact: true)
        XCTAssertTrue(f.tile(6, 1).label.contains("她在这里"))
        app.buttons["fold.lean"].tap()   // to the lamp in one move; a drag this long goes on past it and shuts the book
        wait("loss", "1", exact: true, 12); wait("toast", "她脚下的冰化了"); wait("her", "6,1", exact: true)
        shot("drowned")
        wait("loss", "0", exact: true, 8); wait("her", "5,1", exact: true); wait("me", "1,0", exact: true); wait("said", "她脚下的冰化了")
        XCTAssertEqual(f.phys(), 180)
        app.buttons["undo"].tap(); wait("said", "已撤销"); wait("her", "6,1", exact: true)
    }

    /// Just past upright the hand's view has the lifted page edge-on: with someone up there the camera looks at its front.
    func testTheCameraShowsThePageSheStandsOn() {
        launch(".S......|.....G..")
        XCTAssertEqual(f.probe("cam"), "12")
        XCTAssertLessThanOrEqual(abs(f.creep(to: 68, tol: 7) - 68), 7)
        wait("cam", "56", exact: true)
        let her = app.descendants(matching: .any)["figure.her"], sq = f.tile(5, 1)
        XCTAssertTrue(her.exists); XCTAssertGreaterThan(sq.frame.height, 24, "its squares can be seen and tapped")
        shot("lifted-front")
        open(); wait("cam", "12", exact: true)
    }
}
