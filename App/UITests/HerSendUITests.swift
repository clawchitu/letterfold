import XCTest

/// Ch. 20's third page with her on it, on small boards of its own (12-1's slot, which is a trifold; HerWaxUITests' way): thrown off the book,
/// the two refusals to fold down, and where she is drawn while the leaf leans. Shots: TEST_RUNNER_LF_SHOTS=/dir.
final class HerSendUITests: ReplyUITests {
    private func board(_ rows: String, inner: Bool = false, _ extra: [String] = []) { launch(73, inner: inner, ["-levelMap", rows, "-levelReply", "YES"] + extra) }
    private let near = "S..._..._.._|...........G|....x...x.._"

    /// Shut with the third page still open: it swings out past the left page, she goes with it, and the letter begins again.
    func testThrownOffWithThePage() {
        for (inner, extra) in [(false, []), (false, ["-reduceMotion", "YES"]), (true, [])] as [(Bool, [String])] {
            board(near, inner: inner, extra)
            f.walk(1, 0, wait: 0.6); expect("her", 10, 1, "she answers on the third page")
            pullDown()
            until("toast", "她跟着它甩出了书外")
            shot("send-off\(inner ? "-inner" : "")\(extra.isEmpty ? "" : "-rm")")
            until("said", "她跟着它甩出了书外")
            expect("me", 0, 0, "begun again"); expect("her", 11, 1, "begun again")
            XCTAssertEqual(f.phys(), 180); XCTAssertEqual(f.probe("face"), "0")
            app.terminate()
        }
    }

    /// She stands on it over a stone, or under it: it stops short at 30°, each time with its own reason, and comes up again.
    func testItNeverFoldsDownOntoHer() {
        for (rows, why) in [("..S.xx.___G.|____________", "正下方右页是石头"), ("S.....G.....|............", "它的纸会盖在她身上")] {
            board(rows)
            takeCrease("2", why)
            pullDown()
            until("toast", why); until("said", why)
            shot("send-refused-\(why.count)")
            XCTAssertEqual(f.probe("face"), "2"); XCTAssertEqual(f.phys(), 30)
            pullUp(); XCTAssertEqual(f.phys(), 180)
            takeCrease("0", why)
            app.terminate()
        }
    }

    /// While the leaf leans she is still on the screen, clear of the button under the book, at the angles walked at and past them.
    func testSheIsSeenOnTheLeaningLeaf() {
        for (k, a) in [65, 45, 32].enumerated() {
            board(near, k == 1 ? ["-highContrast", "YES"] : [])
            let got = f.lean(to: a, tol: 5)
            XCTAssertLessThanOrEqual(abs(got - a), 5)
            Thread.sleep(forTimeInterval: 0.8)
            shot("send-lean-\(a)")
            let her = app.descendants(matching: .any)["figure.her"]
            XCTAssertTrue(her.exists)
            XCTAssertLessThan(her.frame.maxY, app.buttons["crease"].frame.minY, "at \(got)")
            XCTAssertGreaterThan(her.frame.minY, 40, "at \(got)")
            app.terminate()
        }
    }

    /// She is on the left page, which lies aside while the third page is folded: her square is read all the same, and only hers.
    func testAsideHerSquareIsStillRead() {
        for inner in [false, true] {
            board("S..._..._.._|G...........", inner: inner)
            func lands(_ c: Int, _ what: String) {
                until("herRotor", "\(c),1"); XCTAssertEqual(f.probe("herRotor"), "\(c),1", what)
                XCTAssertTrue(f.tile(c, 1).waitForExistence(timeout: 3), "\(what), inner \(inner)")
                XCTAssertTrue(f.tile(c, 1).label.contains("她在这里") && f.tile(c, 1).label.contains("第1列"), f.tile(c, 1).label)
            }
            lands(0, "the book's crease"); takeCrease("2", "aside")
            lands(-4, "aside"); XCTAssertFalse(f.tile(-3, 1).exists, "only hers")
            for _ in 0..<3 { app.buttons["fold.more"].tap(); Thread.sleep(forTimeInterval: 0.8) }
            XCTAssertTrue((1..<180).contains(f.phys()), "\(f.phys())")
            lands(-4, "half way"); XCTAssertFalse(f.tile(-3, 1).exists, "only hers")
            shot("send-aside\(inner ? "-inner" : "")")
            app.terminate()

            // you on the right page: the way to her is not blocked by an edge, her page is out of reach
            board("....S..._.._|G...........", inner: inner)
            takeCrease("2", "you on the right page"); lands(-4, "aside, you on the right page")
            expect("me", 0, 0, "the right page")
            // 「下页还有 1 行」 lies over her row until it folds into the mark, and takes the tap
            XCTAssertTrue(app.buttons["grid.more"].waitForNonExistence(timeout: 8))
            f.tile(-4, 1).tap(); until("toast", "左页在一边够不着")
            XCTAssertFalse(f.probe("toast").contains("走不到那里"), f.probe("toast")); expect("me", 0, 0, "no step")
            app.terminate()
        }
    }

    /// Folded over, she stands on the leaf's top layer, and her square says so.
    func testFoldedOverSheIsOnTop() {
        board(near)
        XCTAssertTrue(f.tile(11, 1).label.contains("她在这里"), f.tile(11, 1).label)
        foldThird("near")
        expect("me", 0, 0, "folded"); expect("her", 4, 1, "folded")
        let on = f.tile(4, 1).label
        XCTAssertTrue(on.contains("她在这里") && on.contains("第12列"), on)
        shot("send-folded")
        XCTAssertFalse(f.tile(4, 0).label.contains("第12列"), "through the hole it is the right page")
    }

    /// Sealed to the third page: unfold it and the wax is away from the square it is stuck to, for the ear too; folded back they are one again.
    func testTheThirdPageUnfoldedPartsTheSeal() {
        board("...s........|S.........G.")
        foldThird("sealed"); pullDown(); XCTAssertEqual(f.phys(), 0); Thread.sleep(forTimeInterval: 0.8); pullUp(); XCTAssertEqual(f.phys(), 180)
        XCTAssertTrue(f.tile(3, 0).label.contains("和第12列粘成一格"), f.tile(3, 0).label); shot("send-seal-holds")
        takeCrease("2", "parted"); pullUp(); XCTAssertEqual(f.phys(), 180)
        XCTAssertEqual(f.probe("wax"), "7,0p", "the third page's square keeps a ring, empty"); takeCrease("0", "parted"); XCTAssertEqual(f.probe("wax"), "11,0p")
        let wax = f.tile(3, 0).label, over = f.tile(4, 0).label
        XCTAssertTrue(wax.contains("它粘的那格不在对面") && !wax.contains("粘成一格"), wax); XCTAssertFalse(over.contains("封") || over.contains("粘"), over)
        shot("send-seal-apart")
        foldThird("sealed again")
        XCTAssertTrue(f.tile(3, 0).label.contains("和第12列粘成一格"), f.tile(3, 0).label); XCTAssertFalse(f.probe("wax").contains("p"), f.probe("wax"))
    }

    /// You on the third page's wax, she on the square it is stuck to: taking that crease is the meeting. No word about the page comes first.
    func testTakingTheCreaseCanBeTheMeeting() {
        board("......G.WS..|............")
        f.walk(8, 0, wait: 0.8); expect("me", 8, 0, "on the wax"); expect("her", 7, 0, "beside it")
        app.buttons["crease"].tap()
        let end = Date().addingTimeInterval(8)
        while Date() < end, !app.buttons["win.next"].exists { XCTAssertFalse(f.probe("toast").contains("第三页"), f.probe("toast")); usleep(80_000) }
        XCTAssertTrue(app.buttons["win.next"].exists, "won: said \(f.probe("said"))")
        shot("send-met-by-crease")
    }
}
