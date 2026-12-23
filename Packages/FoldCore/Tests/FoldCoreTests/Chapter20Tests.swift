import XCTest
@testable import FoldCore

/// Vol. 5 ch. 20 「寄」 (fold-proto design-ch20.md): the reply on a trifold. The boards are written out here, so a level of the chapter can be
/// swapped by data alone; the shipped ones are in TraceReplayTests.
final class Chapter20Tests: XCTestCase {
    private let rules = Rules()
    private func level(_ map: String...) -> Level { Level(id: "t", map: map, trifold: true, reply: true) }
    private func walk(_ g: FoldGame, _ cells: (Int, Int)..., file: StaticString = #filePath, line: UInt = #line) {
        for (c, r) in cells { g.step(to: Cell(c, r)); XCTAssertEqual(g.char, Cell(c, r), file: file, line: line) }
    }
    private func foldThird(_ g: FoldGame) { g.switchCrease(); g.setAngle(180); g.switchCrease() }

    // MARK: the third page

    /// She stands on the third page over a stone of the right page: it stops short of her, and the way is clear once she has walked off.
    func testFlapWillNotFoldOntoHer() throws {
        let g = try FoldGame(level: level(".S........x.", ".....xx...G.", "....-.....-."))
        g.switchCrease()
        XCTAssertEqual(g.her, Cell(6, 1), "read again in the third page's view")
        let ev = g.setAngle(180)
        XCTAssertEqual(ev.filter { $0 == .flapRefused(.herStone) }.count, 1)
        XCTAssertEqual(g.angle, 150); XCTAssertEqual(g.her, Cell(6, 1)); XCTAssertFalse(g.closedOnce)
        XCTAssertEqual(g.creaseBlock, .flapFirst)
        g.setAngle(0); g.switchCrease()
        XCTAssertEqual(g.her, Cell(10, 1), "and back"); XCTAssertEqual(g.char, Cell(1, 0))
        walk(g, (1, 1), (2, 1), (2, 0), (1, 0))
        XCTAssertEqual(g.her, Cell(9, 0))
        foldThird(g)
        XCTAssertEqual(g.board.face, 3); XCTAssertEqual(g.her, Cell(6, 0))
        g.setAngle(180); XCTAssertTrue(g.won)
    }

    /// She stands on the right page under paper of the third: it will not cover her. Through a hole it comes down around her.
    func testThirdPageWillNotCoverHer() throws {
        let paper = try FoldGame(level: level("S.....G.....", "............"))
        paper.switchCrease()
        XCTAssertEqual(paper.her, Cell(2, 0))
        XCTAssertTrue(paper.setAngle(180).contains(.flapRefused(.herCover)))
        let hole = try FoldGame(level: level("S.....G..-..", "............"))
        hole.switchCrease()
        XCTAssertFalse(hole.setAngle(180).contains(.flapRefused(.herCover)))
        hole.switchCrease()
        XCTAssertEqual(hole.board.face, 3); XCTAssertEqual(hole.her, Cell(6, 0))
    }

    /// Both of you in its way: your own reason is the one it gives.
    func testYourReasonComesFirst() throws {
        var b = try Board(level: level(".....x....G.", ".....x.....S"))
        b.face = 2
        XCTAssertEqual(rules.flapRefusal(b, Cell(6, 1)), .stone); XCTAssertEqual(rules.flapBlock(b, Cell(7, 1)), nil)
        b.her = Cell(6, 0)
        XCTAssertEqual(rules.flapRefusal(b, Cell(6, 1)), .stone)
        XCTAssertEqual(rules.flapRefusal(b, Cell(7, 1)), .herStone)
        b.her = Cell(-1, 0)
        XCTAssertNil(rules.flapRefusal(b, Cell(7, 1)), "on the left page she is out of its way")
    }

    /// Nobody walks on the third page while it lies folded in its own view (review of #24): from there she could be met without the book shut.
    func testNobodyWalksInTheFoldedView() throws {
        let g = try FoldGame(level: level("s...xx.-.G..", "---S..---...", "------------"))
        g.switchCrease()
        XCTAssertEqual(g.walkBlock, .aside); XCTAssertEqual(g.neighbours, [])
        g.setAngle(180)
        XCTAssertEqual(g.walkBlock, .folded); XCTAssertEqual(g.neighbours, []); XCTAssertNil(g.path(to: Cell(0, 1)))
        for c in [Cell(0, 1), Cell(1, 1), Cell(5, 1), Cell(5, 0), Cell(4, 0)] { XCTAssertEqual(g.step(to: c), [.blocked]) }
        XCTAssertFalse(g.won)
        g.switchCrease(); XCTAssertNil(g.walkBlock); XCTAssertFalse(g.neighbours.isEmpty)
    }

    /// Pressed down, the leaf carries her: she is read on it at once, and the other crease finds her on the same paper. An undo puts her back.
    func testPressedDownSheIsReadAgain() throws {
        let g = try FoldGame(level: level("S...-...-..-", "...........G", "....x...x..-"))
        g.switchCrease()
        XCTAssertEqual(g.her, Cell(7, 1))
        g.pushUndo(); g.setAngle(180)
        let pressed = try XCTUnwrap(g.her)
        var leaf = g.board; leaf.face = 3
        XCTAssertEqual(rules.flapIn(leaf, Cell(4, 1)), pressed, "the third page's outer edge lies against the crease")
        XCTAssertNil(g.creaseBlock); g.switchCrease()
        XCTAssertEqual(g.her, Cell(4, 1))
        g.switchCrease(); XCTAssertEqual(g.her, pressed)
        XCTAssertTrue(g.undo()); XCTAssertEqual(g.her, Cell(7, 1)); XCTAssertEqual(g.angle, 0)
    }

    /// The press moves her: the crane she stands on flies with her, onto the page below. Read again on the pressed leaf, she is not under its
    /// paper, and the fold is not refused after the fact.
    func testCarriedByThePressSheIsReadAgain() throws {
        let g = try FoldGame(level: level("........h...", ".S......G..."))
        walk(g, (1, 0)); XCTAssertEqual(g.her, Cell(8, 0), "on the crane")
        g.switchCrease()
        let ev = g.setAngle(180)
        XCTAssertTrue(ev.contains { if case .herCarried = $0 { return true }; return false })
        XCTAssertFalse(ev.contains { if case .flapRefused = $0 { return true }; return false })
        XCTAssertEqual(g.angle, 180); XCTAssertEqual(g.her, Cell(4, 0))
    }

    /// On the folded leaf she still goes the mirror of your way in view; on the letter's own columns that is the way you go.
    func testSheAnswersOnTheFoldedLeaf() throws {
        let g = try FoldGame(level: level("..S.......G.", "............"))
        XCTAssertEqual(g.step(to: Cell(1, 0)).last, .herStepped(to: Cell(11, 0)))
        g.step(to: Cell(2, 0)); XCTAssertEqual(g.her, Cell(10, 0))
        foldThird(g)
        XCTAssertEqual(g.her, Cell(5, 0))
        XCTAssertEqual(g.step(to: Cell(1, 0)).last, .herStepped(to: Cell(6, 0)))
        foldBack(g)
        XCTAssertEqual(g.her, Cell(9, 0))
    }
    private func foldBack(_ g: FoldGame) { g.switchCrease(); g.setAngle(0); g.switchCrease() }

    // MARK: the book

    /// The book shut with the third page still flat: she goes with it, off the book. The letter starts again laid flat, both of you home.
    func testFlatCloseThrowsHerOff() throws {
        let lv = level("s...xx.-.G..", "---S..---...", "------------")
        let g = try FoldGame(level: lv)
        let ev = g.setAngle(180)
        XCTAssertTrue(ev.herDeath == .off); XCTAssertEqual(ev.last, .laidFlat)
        XCTAssertFalse(ev.contains(.won))
        XCTAssertEqual(g.angle, 0); XCTAssertEqual(g.char, Cell(3, 1)); XCTAssertEqual(g.her, Cell(9, 0)); XCTAssertEqual(g.board.face, 0)
        // the only shut this letter takes comes after the third page is in
        walk(g, (3, 0)); foldThird(g); walk(g, (2, 0), (1, 0), (0, 0))
        g.setAngle(180); XCTAssertTrue(g.won)
    }

    /// Seal, then pass, on a trifold: straight up to the wax she would enter it with you, so nobody moves. One step out of time and it is yours.
    func testFirst20SameBeatRefused() throws {
        let lv = level("---.--------", "-..-----S-xG", "---s-------.", "------------")
        let g = try FoldGame(level: lv)
        foldThird(g)
        XCTAssertEqual(g.her, Cell(4, 1)); XCTAssertEqual(g.char, Cell(7, 1))
        g.setAngle(180); walk(g, (1, 1)); g.setAngle(130); walk(g, (2, 1), (3, 1))
        XCTAssertEqual(g.step(to: Cell(3, 2)), [.refusedTogether(yours: Cell(3, 2), hers: Cell(4, 2))])
        XCTAssertEqual(g.char, Cell(3, 1)); XCTAssertEqual(g.her, Cell(4, 1)); XCTAssertFalse(g.won)
        walk(g, (3, 0), (3, 1)); XCTAssertEqual(g.her, Cell(4, 2))
        walk(g, (3, 2)); XCTAssertTrue(g.won)
        let e = Solver().report(lv, withDifficulty: false)
        XCTAssertEqual([e.solvable, e.needsSeal, e.needsPass, e.needsTrifold, e.needsWait], [true, true, true, true, true])
    }

    /// The solver takes a game up in the third page's own view, her with it.
    func testSolverTakesUpTheThirdPage() throws {
        let lv = level("s...xx.-.G..", "---S..---...", "------------"), g = try FoldGame(level: lv), solver = Solver()
        g.switchCrease()
        XCTAssertTrue(solver.canStillWin(lv, board: g.board, from: g.char, angle: 0))
        g.setAngle(180)
        XCTAssertTrue(solver.canStillWin(lv, board: g.board, from: g.char, angle: 180))
    }

    /// And reads her where she is. You cannot move and she never gets into your stack, so there is no way; her column in the third page's view,
    /// taken for one of the book's, would be the very square over you.
    func testSolverReadsHerInTheThirdPagesView() throws {
        let lv = level("..xS....G...", "...x........"), g = try FoldGame(level: lv), solver = Solver()
        g.switchCrease(); XCTAssertEqual(g.her, Cell(4, 0))
        XCTAssertFalse(solver.canStillWin(lv, board: g.board, from: g.char, angle: 0))
        g.setAngle(180); XCTAssertEqual(g.angle, 180)
        XCTAssertFalse(solver.canStillWin(lv, board: g.board, from: g.char, angle: 180))
    }

    // MARK: the shipped letters

    /// Wax only ever on the left page of a trifold (map columns 0–3). The solver does not know of a walk taken while the third page's own crease is
    /// in hand, which only wax on the other two pages makes worth taking (fold-proto #14), so its word on such a level could not be trusted.
    func testWaxOnATrifoldIsOnTheLeftPage() throws {
        let pack = try LevelPack.bundled(), n = pack.config.columnsPerPage
        var drops = 0
        for lv in pack.levels where lv.isTrifold {
            for row in lv.map { for (c, t) in row.enumerated() where "swW".contains(t) { drops += 1; XCTAssertLessThan(c, n, "\(lv.id): \(row)") } }
        }
        XCTAssertGreaterThan(drops, 0, "first20 and send20 have some")
    }

    /// What is told of a square is told by the letter's own columns, whichever crease is in hand: so are the squares a note speaks of.
    func testColumnsAreToldByTheLettersOwnNumbers() throws {
        //                                                left | right | third: over the right page's gap (4, 0) lies paper (11, 0)
        let g = try FoldGame(level: Level(id: "t", map: ["S...-....x..", "........-..G"], trifold: true, reply: true))
        let told = { (v: Int, r: Int) in g.board.letterColumn(v, r) }
        func note(_ v: Int, _ r: Int) -> CellFacts.Note? { g.rules.facts(g.board, Cell(v, r), posture: g.posture, shade: g.shade, figure: g.char, angle: g.angle).note }
        XCTAssertEqual((0..<12).map { told($0, 0) }, Array(0..<12), "laid out")

        g.switchCrease(); XCTAssertEqual(g.board.face, 2)
        XCTAssertEqual((-4..<8).map { told($0, 0) }, Array(0..<12), "the third page's crease: the left page aside, then right and third")
        guard case let .covers(gap)? = note(7, 0) else { return XCTFail("\(String(describing: note(7, 0)))") }
        XCTAssertEqual(gap, 1); XCTAssertEqual(told(gap - 1, 0), 4, "it comes down on column 5, not 1")
        guard case let .stoneShadow(under)? = note(5, 0) else { return XCTFail("\(String(describing: note(5, 0)))") }
        XCTAssertEqual(told(under - 1, 0), 6)

        g.setAngle(180); g.switchCrease(); XCTAssertEqual(g.board.face, 3)
        XCTAssertEqual((0..<8).map { told($0, 1) }, [0, 1, 2, 3, 11, 10, 9, 7], "folded: the third page on top, the right page through its hole")
        XCTAssertEqual(told(-1, 0), 3); XCTAssertEqual(told(12, 0), 12)

        let two = try FoldGame(level: Level(id: "t", map: ["S......G"], reply: true))
        XCTAssertEqual((0..<8).map { two.board.letterColumn($0, 0) }, Array(0..<8))
    }
}
