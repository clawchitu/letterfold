import XCTest

/// Ch. 20: the 「?」, the undo and the pause after a death with the third page's own crease in hand, on 20-1 (any board of it) and on small
/// boards of their own (12-1's slot, as HerSendUITests). Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class ThirdPageGuideUITests: ReplyUITests {
    private var first: Int { Self.plans.first { $0.chapter == 20 }!.n }
    private let toBook = "换回书的折痕"
    private func board(_ rows: String, _ extra: [String] = []) { launch(73, ["-levelMap", rows, "-levelReply", "YES"] + extra) }

    /// Press 「?」; the level's opening line may come first.
    private func ask(_ want: String, _ what: String, line: UInt = #line) {
        for _ in 0..<2 {
            app.buttons["hint"].tap()
            let end = Date().addingTimeInterval(8)
            while Date() < end { if f.probe("toast").contains(want) { return }; usleep(80_000) }
        }
        XCTFail("\(what): \(f.probe("toast")), not \(want)", line: line)
    }

    /// Lying flat or folded on its own crease, the way on is the book's: that crease first. Half way, where the third page is to go, never an angle.
    func testTheWayOnBeginsWithTheCreaseInHand() {
        launch(first, ["-hintAfter", "1"])
        takeCrease("2", "flat")
        ask(toBook, "flat"); shot("guide-to-book")
        XCTAssertTrue(f.probe("said").contains("第三页"), "the button by its name: \(f.probe("said"))")
        takeCrease("0", "flat"); ask("沿虚线", "the book's again")
        app.terminate()

        launch(first, ["-hintAfter", "1"])
        takeCrease("2", "folded"); pullDown()
        let end = Date().addingTimeInterval(4)
        while Date() < end, f.probe("face") != "3" { usleep(60_000) }
        XCTAssertEqual(f.probe("face"), "3")
        app.buttons["undo"].tap(); until("said", "已撤销")
        XCTAssertEqual(f.probe("face"), "2"); XCTAssertEqual(f.phys(), 0)
        ask(toBook, "folded, its crease taken back")
        takeCrease("3", "folded")
        app.terminate()

        launch(first, ["-hintAfter", "1"])
        takeCrease("2", "half way")
        for _ in 0..<3 { app.buttons["fold.more"].tap(); Thread.sleep(forTimeInterval: 0.8) }
        XCTAssertTrue((1..<180).contains(f.phys()), "\(f.phys())")
        app.buttons["hint"].tap(); Thread.sleep(forTimeInterval: 1.5)
        if !f.probe("toast").contains("第三页") { app.buttons["hint"].tap() }
        until("toast", "第三页")
        let said = f.probe("toast")
        XCTAssertTrue(said.contains("折到底") || said.contains("放平") || said.contains("斜到约"), said); XCTAssertFalse(said.contains("180°") || said.contains(" 0°"), said)
    }

    /// The answer nobody waits for any more, as in ch. 17: here the other crease, an undo, the way out.
    func testAnAnswerForAnotherPositionIsNeverShown() {
        for what in ["crease", "undo", "leave"] {
            launch(first, ["-hintAfter", "1", "-solveSlow", "5"])
            takeCrease("2", what)
            app.buttons["hint"].tap(); until("thinking", "1")
            switch what {
            case "crease": takeCrease("0", what)
            case "undo": app.buttons["undo"].tap(); until("said", "已撤销")
            default:
                app.buttons["nav.book"].tap()
                XCTAssertTrue(app.buttons["map.continue"].waitForExistence(timeout: 5)); app.buttons["map.continue"].tap()
                XCTAssertTrue(fold.waitForExistence(timeout: 8))
            }
            let end = Date().addingTimeInterval(6)
            while Date() < end {
                XCTAssertEqual(f.probe("thinking"), "0", what)
                for w in [toBook, "沿虚线"] { XCTAssertFalse((f.probe("said") + f.probe("toast")).contains(w), "\(what): \(w)") }
                usleep(300_000)
            }
            app.terminate()
        }
    }

    /// Asked in the moment before the folded third page lets go of its crease by itself: the answer is for the book's crease, and it comes.
    func testAskedAsTheCreaseLetsGo() {
        launch(first, ["-hintAfter", "1", "-solveSlow", "1"])
        app.buttons["hint"].tap(); Thread.sleep(forTimeInterval: 2.5)   // the level's opening line first
        takeCrease("2", "asked"); app.buttons["fold.close"].tap()
        let there = Date().addingTimeInterval(4)
        while Date() < there, f.phys() != 0 { usleep(20_000) }
        app.buttons["hint"].tap()
        until("face", "3"); XCTAssertEqual(f.probe("face"), "3")
        let end = Date().addingTimeInterval(8)
        while Date() < end, !f.probe("toast").contains("沿虚线"), !f.probe("toast").contains("合上"), !f.probe("toast").contains("斜") { usleep(80_000) }
        let said = f.probe("toast")
        XCTAssertTrue(["沿虚线", "合上", "斜"].contains { said.contains($0) }, said); XCTAssertFalse(said.contains(toBook), said)
    }

    /// A stone on the third page, folded in, comes down on you: until that has been seen the third page stays folded.
    func testADeathIsSeenOnThePageAsItWas() {
        board("S.......x...|...........G", ["-hingeSlow", "4"])
        for end in ["nothing", "undo", "restart"] {
            foldThird(end)
            app.buttons["fold.close"].tap()
            until("loss", "1")
            XCTAssertEqual(f.probe("face"), "3", "still folded")
            if end == "nothing" { shot("send-crushed") } else { app.buttons[end].tap() }
            let until = Date().addingTimeInterval(10)
            while Date() < until, f.probe("loss") != "0" { usleep(60_000) }
            XCTAssertEqual(f.probe("loss"), "0"); expect("me", 0, 0, end); XCTAssertEqual(f.phys(), 180, end)
            // the undo goes back to before the book was shut, the others to the beginning
            XCTAssertEqual(f.probe("face"), end == "undo" ? "3" : "0", end)
            if end == "undo" { app.buttons["restart"].tap(); expect("her", 11, 1, "begun again") }
            Thread.sleep(forTimeInterval: 0.6)
        }
    }

    /// Thrown off with the third page, and taken back: they stand where they stood, and the 「?」 answers from there.
    func testTakenBackAfterBeingThrownOff() {
        board("S..._..._.._|...........G|....x...x.._", ["-hingeSlow", "4", "-hintAfter", "1"])
        f.walk(1, 0, wait: 0.6); expect("her", 10, 1, "she answers")
        pullDown(); until("loss", "1")
        app.buttons["undo"].tap(); until("said", "已撤销")
        expect("me", 1, 0, "back"); expect("her", 10, 1, "back"); XCTAssertEqual(f.phys(), 180); XCTAssertEqual(f.probe("face"), "0")
        XCTAssertFalse(f.probe("toast").contains("甩出"), f.probe("toast"))
        app.buttons["hint"].tap()
        let end = Date().addingTimeInterval(8)
        while Date() < end, f.probe("toast").isEmpty, !app.buttons["guide.back"].exists { usleep(80_000) }
        XCTAssertTrue(!f.probe("toast").isEmpty || app.buttons["guide.back"].exists)
    }

    /// In the third page's own view a square is still told by the letter's columns, and so is the one it will come down on.
    func testColumnsAreTheLettersOwn() {
        board("S..._.......|...........G")
        takeCrease("2", "labels")
        let on = f.tile(7, 0).label
        XCTAssertTrue(on.contains("第12列"), on); XCTAssertTrue(on.contains("第5列"), on); XCTAssertFalse(on.contains("第1列"), on)
    }
}
