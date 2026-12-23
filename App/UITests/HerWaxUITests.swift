import XCTest

/// Ch. 19's wax, on small boards of its own (HerFerryUITests' way, on 17-1's slot): what it says before and after it seals, the step over
/// it with the book open, the step it refuses you both, and the stone it is stuck to. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class HerWaxUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    override func setUp() { continueAfterFailure = false }

    func launch(_ rows: String?, _ extra: [String] = [], level: Int = 97) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "\(level)"]
                            + (rows.map { ["-levelMap", $0, "-levelReply", "YES"] } ?? []) + ["-buttonControl", "YES", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra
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
    func label(_ c: Int, _ r: Int, _ want: String, line: UInt = #line) { XCTAssertTrue(f.tile(c, r).label.contains(want), f.tile(c, r).label, line: line) }
    func shot(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["LF_SHOTS"], !dir.isEmpty else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
    func shut() { f.drag(0.30, 0.86) }
    func open() { f.drag(0.78, 0.22) }
    let refused = "别两个人一起进来"

    /// Paper, then one square with the one facing it, for good: said once when it seals, and on both halves ever after.
    func testTheWaxSealsAndIsCrossed() {
        for hc in [false, true] {
            launch(".Ss....G|.xs.....", hc ? ["-highContrast", "YES"] : [])
            label(2, 0, "封蜡"); label(2, 0, "合上会和第6列粘成一格"); label(5, 0, "合上会和第3列粘成一格")
            shot("wax-soft\(hc ? "-hc" : "")")
            shut(); wait("toast", "蜡封住了：第3列和第6列粘成一格"); wait("said", "蜡封住了")
            shot("wax-shut\(hc ? "-hc" : "")")
            open()
            label(2, 0, "封住的蜡"); label(2, 0, "书开着也能跨过去"); label(5, 0, "书开着也能跨过去")
            shot("wax-open\(hc ? "-hc" : "")")
            f.walk(2, 0, wait: 0.8); wait("her", "6,0", exact: true)
            f.walk(5, 0, wait: 0.2); wait("me", "5,0", exact: true); wait("her", "5,0", exact: true)
            XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "you met over the wax, the book open")
            shot("wax-met\(hc ? "-hc" : "")")
            app.terminate()
        }
    }

    /// While the page leans the far half is there to be tapped, though nobody stands on that page yet.
    func testItIsCrossedWhileThePageLeans() {
        launch("...S.x..|.x.s..G.")
        shut()
        XCTAssertLessThanOrEqual(abs(f.creep(to: 60, tol: 5) - 60), 5)
        f.walk(3, 1, wait: 0.8); wait("me", "3,1", exact: true)
        shot("wax-lean")
        let far = f.tile(4, 1)
        XCTAssertTrue(far.exists); far.tap()
        wait("me", "4,1", exact: true)
        shot("wax-lean-crossed")
    }

    /// 「蜡一次只收一个」: a walk stops where she would come in with you, and says so with where it got to; so does the step on its own.
    func testNotBothAtOnce() {
        for rm in [false, true] {
            launch(".Ss....G|.xs.....", rm ? ["-reduceMotion", "YES"] : [])
            shut(); open()
            f.walk(0, 0, wait: 0.8); wait("her", "7,0", exact: true)
            f.walk(2, 0, wait: 0.8)
            wait("me", "1,0", exact: true); wait("her", "6,0", exact: true); wait("toast", refused); wait("said", refused)
            XCTAssertTrue(f.probe("said").contains("第2列"), f.probe("said"))
            Thread.sleep(forTimeInterval: 4.6)   // the caption has gone
            f.walk(2, 0, wait: 0.1); shot("wax-refused\(rm ? "-rm" : "")")
            wait("toast", refused); wait("me", "1,0", exact: true); wait("her", "6,0", exact: true)
            app.terminate()
        }
    }

    /// Stuck to a stone it leads nowhere, and says that the stone is held; taken back, it is paper again.
    func testAStoneIsHeldAndUndoFreesIt() {
        launch("S.s..x..|......G.")
        label(2, 0, "合上会和第6列粘成一格")
        shut(); open()
        label(5, 0, "再合也压不到"); label(2, 0, "再合也压不到"); XCTAssertFalse(f.tile(5, 0).label.contains("跨过去"))
        shot("wax-stone")
        for _ in 0..<3 where !f.tile(2, 0).label.contains("合上会") { app.buttons["undo"].tap(); Thread.sleep(forTimeInterval: 0.8) }
        label(2, 0, "合上会和第6列粘成一格")
    }

    /// A ring round the drop: it is sealed, open as shut. What it holds: a stone, a gap; a way across only where there is one.
    func testWhatIsSealedIsSeen() {
        for hc in [false, true] {
            launch("Ss..x...|......G.", hc ? ["-highContrast", "YES"] : [])
            XCTAssertEqual(f.probe("wax"), "")
            shut(); wait("wax", "1,0r")
            open(); wait("wax", "1,0rb 6,0b", exact: true)
            shot("wax-ring\(hc ? "-hc" : "")")
            app.terminate()
        }
        launch("S.s..x..|.s...._G")
        shut(); open()
        wait("wax", "2,0r 5,0s 1,1r 6,1g", exact: true)
        shot("wax-ring-stone")
    }

    /// One press, one beat: felt, heard and said once. Undone or called off, nothing of it is left on the page or on the screen.
    func testTheBeatIsOnceAndGoesWithTheUndo() {
        launch(".Ss....G|.xs.....")
        shut(); wait("toast", "蜡封住了"); wait("seals", "1", exact: true)
        Thread.sleep(forTimeInterval: 1.5); XCTAssertEqual(f.probe("seals"), "1")
        app.buttons["undo"].tap()
        wait("said", "已撤销"); wait("toast", "", exact: true, 0.8); XCTAssertEqual(f.probe("wax"), "")
        Thread.sleep(forTimeInterval: 1.5); XCTAssertEqual(f.probe("seals"), "0")
        label(2, 0, "合上会和第6列粘成一格")
        // the book opened, shut again: it was sealed long ago
        shut(); wait("seals", "1", exact: true); open(); shut(); Thread.sleep(forTimeInterval: 1); XCTAssertEqual(f.probe("seals"), "1")
    }

    /// Folded a step at a time the page rests at 15° (physical): the wax has stuck by then, so the seal comes down there, not when the book is shut
    /// at last. A step back up, and the way across is on the page.
    func testTheSealComesDownWhereTheStepsStop() {
        launch(".Ss....G|.xs.....")
        app.buttons["fold.lean"].tap(); wait("angle", "45", exact: true)
        app.buttons["fold.more"].tap(); wait("angle", "30", exact: true)
        XCTAssertEqual(f.probe("seals"), "0"); XCTAssertEqual(f.probe("wax"), "")
        app.buttons["fold.more"].tap(); wait("angle", "15", exact: true)
        wait("seals", "1", exact: true); wait("toast", "蜡封住了：第3列和第6列粘成一格"); wait("said", "蜡封住了"); wait("wax", "2,0r")
        shot("wax-rest-15")
        app.buttons["fold.less"].tap(); wait("angle", "30", exact: true); wait("wax", "2,0rb")
        XCTAssertEqual(f.probe("seals"), "1")
        shot("wax-rest-30")
    }

    /// 19-3 another way, where the fold that meets is the one that seals: the seal comes down all the same, and what it holds is seen.
    func testTheFoldThatMeetsSealsToo() {
        launch(nil, level: 109)
        f.walk(0, 3, wait: 0.6); f.walk(3, 3, wait: 1.2); wait("me", "3,3", exact: true)
        XCTAssertLessThanOrEqual(abs(f.creep(to: 50, tol: 8) - 50), 8)
        f.walk(3, 0, wait: 1.2); wait("me", "3,0", exact: true)
        app.buttons["fold.lean"].tap(); wait("angle", "45", exact: true); app.buttons["fold.more"].tap(); wait("angle", "30", exact: true)
        f.walk(0, 0, wait: 1.2); wait("me", "0,0", exact: true); XCTAssertEqual(f.probe("seals"), "0")
        shut()
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8))
        wait("wax", "2,2r 5,2s", exact: true); wait("seals", "1", exact: true)
        shot("wax-met-19-3")
        // a touch while the page is still on its way
        launch("S.s....G|.x......", ["-hingeSlow", "6"])
        app.buttons["fold.close"].tap(); wait("aha", "1", exact: true, 20)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 3))
        wait("seals", "1", exact: true); wait("wax", "2,0r")
    }

    /// Reduce Motion, 19-7: the fold that seals also carries her, and all of it is there at once. The seal is said first, then her ride.
    func testTheRideIsSaidAfterTheSeal() {
        launch(nil, ["-reduceMotion", "YES"], level: 113)
        f.walk(1, 1, wait: 0.8)
        XCTAssertLessThanOrEqual(abs(f.creep(to: 55, tol: 8) - 55), 8)
        f.walk(2, 2, wait: 1.2); wait("her", "4,1", exact: true)
        app.buttons["fold.close"].tap()
        wait("toast", "蜡封住了"); wait("toast", "影子载着她"); wait("her", "5,1", exact: true)
    }

    /// A step taken back is not the seal taken back: that stays as it is. (Its caption too; the count goes to 0 with it.)
    func testAnotherMoveUndoneLeavesTheSeal() {
        launch(".Ss.....|.xs...G.")
        shut(); wait("seals", "1", exact: true)
        f.walk(0, 0, wait: 0.6); wait("me", "0,0", exact: true)
        app.buttons["undo"].tap(); wait("said", "已撤销"); wait("me", "1,0", exact: true)
        XCTAssertEqual(f.probe("seals"), "1"); XCTAssertNotEqual(f.probe("wax"), "")
    }
}
