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
}
