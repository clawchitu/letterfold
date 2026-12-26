import XCTest

/// Vol. 5's levels played by hand: real one-finger drags and real taps, both figures checked after every act (chapters 17 to 20; the
/// acts are written out in Chapter17UITests, generated in ReplyPlan.swift). Shots: TEST_RUNNER_LF_SHOTS=/dir.
class ReplyUITests: PlaythroughUITests {
    override func testPlaythroughAllLevels() {}

    /// The solutions: you and her after each act. `at` is on the page you stand on; the shut book has one square per stack, columns 0–3.
    enum Act {
        /// Tap your next square; she ends on `her`.
        case step(Int, Int, her: (Int, Int))
        /// Lean to a page angle inside the range where the rest of the solution holds (the hint's own angle is in it).
        case lean(Int, tol: Int, her: (Int, Int))
        case shut(her: (Int, Int)), open(her: (Int, Int))
        /// The third page onto the right one, and off it again; the book's crease is in hand before and after.
        case foldThird(her: (Int, Int)), unfoldThird(her: (Int, Int))
        /// The act that wins: she is on your square.
        case last(Int, Int), lastShut
    }

    /// A picture after every act (TEST_RUNNER_LF_EVERY=1), to look a whole letter over.
    let everyAct = ProcessInfo.processInfo.environment["LF_EVERY"] == "1"

    func launch(_ n: Int, inner: Bool = false, _ extra: [String] = [], reset: Bool = true, buttons: Bool = true) {
        app = XCUIApplication()
        app.launchArguments = (reset ? ["-resetProgress", "YES"] : []) + ["-noSlips", "YES", "-noOpener", "YES", "-probe", "YES", "-buttonControl", buttons ? "YES" : "NO",
                               "-startLevel", "\(n)", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"] + (inner ? ["-duoInnerSim", "YES"] : []) + extra
        app.launchQuietly()
        f = FoldDriver(app: app, vertical: inner)
        XCTAssertTrue(fold.waitForExistence(timeout: 8), "\(n)")
        Thread.sleep(forTimeInterval: 1.2)
    }

    /// The level's number, wherever the title is: at the largest text sizes it is not in the top bar.
    func titled(_ number: String, line: UInt = #line) {
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", number)).firstMatch.waitForExistence(timeout: 4), number, line: line)
    }
    /// 「折 8，标准 3」 in the contents: par is the solution's, and a finger that felt its way there in several drags took more folds, never fewer.
    func tookFolds(_ row: XCUIElement, _ p: Plan, line: UInt = #line) {
        let said = row.value as? String ?? "", n = said.split { !$0.isNumber }.compactMap { Int($0) }
        XCTAssertTrue(said.contains("标准 \(p.folds)") && n.count >= 2 && n[n.count - 2] >= p.folds, "\(p.id): \(said)", line: line)
    }

    /// Shut, either square of a stack will do.
    func cell(_ c: Int, _ r: Int) -> String { f.phys() == 0 && c > 3 ? "\(7 - c),\(r)" : "\(c),\(r)" }
    func probed(_ key: String) -> String {
        let p = f.probe(key).split(separator: ",").compactMap { Int($0) }
        return p.count == 2 ? cell(p[0], p[1]) : f.probe(key)
    }
    func expect(_ key: String, _ c: Int, _ r: Int, _ what: String) {
        let until = Date().addingTimeInterval(4)
        while Date() < until { if probed(key) == cell(c, r) { return }; usleep(80_000) }
        shot("fail-\(key)")
        XCTFail("\(what): \(key) at \(probed(key)), not \(cell(c, r)); page \(f.phys())°, said \(f.probe("said"))")
    }

    func play(_ id: String, _ acts: [Act], shots: Set<Int> = []) {
        run(id, acts, shots: shots)
        XCTAssertTrue(app.buttons["win.next"].waitForExistence(timeout: 8), "\(id) is won")
        // whoever a leaning page covers is drawn once more on top of it, in the same place
        let you = app.descendants(matching: .any).matching(identifier: "figure").firstMatch
        let her = app.descendants(matching: .any).matching(identifier: "figure.her").firstMatch
        guard you.exists && her.exists else { shot("fail-\(id)-figures"); XCTFail("\(id): you \(you.exists), she \(her.exists)"); return }
        // 「下一关」 is in the footer's place, not over the two of them (20-7 ends in the bottom row)
        let next = app.buttons["win.next"].frame.insetBy(dx: 1, dy: 1)
        for r in [next, you.frame, her.frame] { XCTAssertGreaterThan(min(r.width, r.height), 5, "\(id): \(r)") }
        for (who, el) in [("you", you), ("she", her)] { XCTAssertFalse(next.intersects(el.frame), "\(id): \(who) \(el.frame) under \(next)") }
        let dx = abs(you.frame.midX - her.frame.midX), dy = abs(you.frame.midY - her.frame.midY)
        // on one square they stand side by side. Only over the wax, with the book open, is each on a half of it, across the crease (ch. 19)
        let apart = f.phys() != 0 && f.probe("me") != f.probe("her")
        XCTAssertGreaterThan(apart ? max(dx, dy) : dx, 4, "\(id): not one on the other")
    }
    func run(_ id: String, _ acts: [Act], shots: Set<Int> = []) {
        for (k, act) in acts.enumerated() {
            let what = "\(id) act \(k)"
            switch act {
            case let .step(c, r, her):
                f.walk(c, r, wait: 0.5)
                expect("me", c, r, what); expect("her", her.0, her.1, what)
            case let .lean(p, tol, her):
                // from shut the page comes up freely; a page she or you ride on is crept, never past the target
                // (17-3's 29–33 is too fine for that on the inner display: `lean` comes back up to it, as a hand watching the readout does)
                let got = tol < 3 && f.vertical ? f.lean(to: p, tol: tol) : f.creep(to: p, tol: tol)
                XCTAssertLessThanOrEqual(abs(got - p), tol, "\(what): leans to \(p), at \(got)")
                Thread.sleep(forTimeInterval: restWait)
                expect("her", her.0, her.1, what)
            case let .shut(her): shutBook(); XCTAssertEqual(f.phys(), 0, what); expect("her", her.0, her.1, what)
            case let .open(her):
                if hasThirdPage { pullUp() } else if f.vertical { f.dragX(0.26, 0.97) } else { f.drag(0.78, 0.22) }
                XCTAssertEqual(f.phys(), 180, what); expect("her", her.0, her.1, what)
            case let .foldThird(her): foldThird(what); expect("her", her.0, her.1, what)
            case let .unfoldThird(her):
                takeCrease("2", what); pullUp(); XCTAssertEqual(f.phys(), 180, what); takeCrease("0", what)
                expect("her", her.0, her.1, what)
            case let .last(c, r): f.walk(c, r, wait: 0.2)
            case .lastShut: shutBook()
            }
            if everyAct || shots.contains(k) { shot("\(id)-act\(k)") }
        }
    }
    // MARK: a third page (chapter 20)

    /// The crease in hand, as a fraction of the screen's height.
    private func creaseY() -> Double { (Double(f.probe("crease")) ?? 0) / Double(app.frame.height) }
    var hasThirdPage: Bool { app.buttons["crease"].exists }
    /// Pull the leaf in hand right down; the leaf is two pages long, so the grip is measured from the crease (Chapter12UITests).
    func pullDown() {
        if f.vertical { f.dragX(0.74, 0.03) } else { let c = creaseY(); f.drag(c - 0.10, 0.985) }
    }
    func pullUp() {
        if f.vertical { f.dragX(0.26, 0.97) } else { let c = creaseY(); f.drag(min(0.94, c + 0.12), 0.03) }
    }
    /// 「第三页」: the other crease.
    func takeCrease(_ face: String, _ what: String) {
        app.buttons["crease"].tap()
        let end = Date().addingTimeInterval(3)
        while Date() < end, f.probe("face") != face { usleep(60_000) }
        XCTAssertEqual(f.probe("face"), face, "\(what): \(f.probe("toast"))")
        Thread.sleep(forTimeInterval: 0.5)
    }
    /// The third page onto the right one, and the book's crease back in hand: it changes over by itself once the page lies folded.
    func foldThird(_ what: String) {
        takeCrease("2", what)
        // the crease changes over as soon as the page lies down: a second pull goes out only if the first has come to rest short of that, or it shuts the book
        for _ in 0..<3 where f.probe("face") == "2" && f.phys() != 0 {
            pullDown()
            let rest = Date().addingTimeInterval(2)
            while Date() < rest, f.probe("face") == "2", f.phys() != 0 { usleep(60_000) }
        }
        let end = Date().addingTimeInterval(4)
        while Date() < end, f.probe("face") != "3" { usleep(60_000) }
        XCTAssertEqual(f.probe("face"), "3", "\(what): folded over, said \(f.probe("said"))"); XCTAssertEqual(f.phys(), 180, what)
        Thread.sleep(forTimeInterval: 0.5)
    }
    func shutBook() {
        if hasThirdPage { pullDown() } else if f.vertical { f.dragX(0.74, 0.03) }
        else { f.drag(f.grip.close, f.grip.open) }
    }

    /// One step by 「走」 and its arrows, the panel put away again: no square is touched.
    func press(_ way: String, _ c: Int, _ r: Int, her: (Int, Int), _ what: String) {
        let arrow = app.buttons["step.\(way)"]
        app.buttons["walk.tab"].tap()
        XCTAssertTrue(arrow.waitForExistence(timeout: 3), what); arrow.tap()
        app.buttons["walk.close"].tap()
        XCTAssertTrue(arrow.waitForNonExistence(timeout: 3), what)
        expect("me", c, r, what); expect("her", her.0, her.1, what)
    }

    func until(_ key: String, _ want: String) {
        let end = Date().addingTimeInterval(5)
        while Date() < end { if f.probe(key).contains(want) { return }; usleep(60_000) }
        shot("fail-\(key)")
        XCTFail("\(key): \(f.probe(key)), not \(want); said \(f.probe("said"))")
    }
}
