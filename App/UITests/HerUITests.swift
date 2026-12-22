import XCTest

/// Vol. 5's rule, on small boards of its own (-levelMap with -levelReply on 3-2's slot): she answers every step, and all of it is said;
/// both deaths, undo and restart bring her along; meeting her neither shuts nor opens the book. Also here: a page touched while it
/// is still turning (-hingeSlow) ends up where it was going.
final class HerUITests: XCTestCase {
    var app: XCUIApplication!
    var f: FoldDriver!
    override func setUp() { continueAfterFailure = false }

    func launch(_ rows: String, _ extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-resetProgress", "YES", "-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-startLevel", "15", "-levelMap", rows, "-levelReply", "YES",
                               "-buttonControl", "YES", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + extra
        app.launch()
        f = FoldDriver(app: app)
        XCTAssertTrue(f.fold.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 1.2)
    }
    /// Wait for a probe field to be (or to hold) something.
    func wait(_ key: String, _ want: String, exact: Bool = false, _ time: TimeInterval = 5, line: UInt = #line) {
        let until = Date().addingTimeInterval(time)
        while Date() < until { let v = f.probe(key); if exact ? v == want : v.contains(want) { return }; usleep(80_000) }
        XCTFail("\(key): \(f.probe(key)), not \(want)", line: line)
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

    func testEitherDeathIsToldOnce() {
        // her start faces a stone: closing at once would lose her at every step of the turn
        launch(".__.S.._|___.__._|.x.___._|G._._.xx")
        f.drag(0.30, 0.86)
        wait("said", "石头压住了她"); wait("her", "0,3", exact: true); wait("me", "4,0", exact: true)
        XCTAssertEqual(f.probe("said").components(separatedBy: "石头压住了她").count, 2, f.probe("said"))
        app.buttons["undo"].tap()
        wait("said", "已撤销"); XCTAssertEqual(f.phys(), 180)
        // yours: under the stone facing (0, 0)
        launch(".S.....x|........|G.......")
        f.tile(0, 0).tap(); wait("her", "1,2", exact: true)
        f.drag(0.30, 0.86)
        wait("said", "压住了你"); wait("her", "0,2", exact: true); wait("me", "1,0", exact: true)
        app.buttons["undo"].tap()
        wait("me", "0,0", exact: true); wait("her", "1,2", exact: true)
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
}
