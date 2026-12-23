import XCTest
@testable import FoldCore

/// A sealed pair is two squares of the paper (fold-proto docs/trace-format.md §6). The third page unfolded from between them, or folded in between,
/// parts them: the seal does nothing then, touches no other page, and holds again when they face each other again. No trajectory of the
/// fixtures goes where the old rule had a false bridge, so these are fold-proto's tools/test.js tests of it, one for one.
final class SealPageTests: XCTestCase {
    private let rules = Rules(), solver = Solver()
    private func level(_ map: [String], trifold: Bool = true, reply: Bool = false) -> Level { Level(id: "t", map: map, trifold: trifold, reply: reply) }
    private func game(_ map: [String], reply: Bool = false) throws -> FoldGame { try FoldGame(level: level(map, reply: reply)) }
    /// Takes the third page's crease, turns it to `a`, and takes the book's again.
    private func third(_ g: FoldGame, to a: Double, line: UInt = #line) {
        XCTAssertEqual(g.switchCrease(), [.creased(face: 2)], line: line); g.setAngle(a)
        XCTAssertEqual(g.switchCrease(), [.creased(face: a == 0 ? 0 : 3)], line: line)
    }
    private func shut(_ g: FoldGame) { g.setAngle(180); g.setAngle(0) }
    /// The visible columns of row `r` that are half of a pair that holds.
    private func pair(_ b: Board, _ r: Int = 0) -> [Int] { (0..<b.w).filter { rules.sealedAt(b, Cell($0, r)) } }
    /// How many squares are in shadow, leaning at 120° and 140°.
    private func dark(_ g: FoldGame) -> Int { defer { g.setAngle(0) }; return [120.0, 140].map { g.setAngle($0); return g.shade.count }.reduce(0, +) }

    /// As it was reported: the wax took the third page's paper (map column 11), and the right page's gap said it was sealed.
    func testTheSealStaysOnThePageItWasMadeOn() throws {
        let pack = try LevelPack.bundled(), g = try FoldGame(level: try XCTUnwrap(pack.levels.first { $0.id == "first20" }), config: pack.config)
        third(g, to: 180); shut(g)
        XCTAssertEqual(g.board[3, 2], .sealedOver); XCTAssertEqual(pair(g.board, 2), [3, 4]); XCTAssertEqual(rules.sealView(g.board, Cell(3, 2)), .holds)
        third(g, to: 0)
        XCTAssertEqual(g.board[3, 2], .sealedOver); XCTAssertEqual(g.board[4, 2], .empty)
        XCTAssertEqual(pair(g.board, 2), [], "a gap no wax ever touched"); XCTAssertEqual(rules.sealView(g.board, Cell(3, 2)), .apart)
        third(g, to: 180)
        XCTAssertEqual(pair(g.board, 2), [3, 4], "folded back, it is still sealed")
    }

    func testNoWayAcrossOntoAPageTheWaxNeverTouched() throws {
        let g = try game(["..Ss........", "-----------G"])
        third(g, to: 180); shut(g); g.step(to: Cell(3, 0))
        XCTAssertTrue(g.neighbours.contains(Cell(4, 0)), "over the wax onto the third page")
        third(g, to: 0)
        XCTAssertEqual(g.neighbours, [Cell(2, 0)], "the right page has paper there, and no way to it"); XCTAssertEqual(g.step(to: Cell(4, 0)), [.blocked])
        third(g, to: 180); XCTAssertTrue(g.neighbours.contains(Cell(4, 0)), "and folded back there is one again")
    }

    func testNorOntoTheThirdPageFoldedInBetween() throws {
        let g = try game(["..Ss........", "-----------G"])
        shut(g); g.step(to: Cell(3, 0))
        XCTAssertEqual(g.board[3, 0], .sealed); XCTAssertEqual(pair(g.board), [3, 4])
        third(g, to: 180); shut(g)
        XCTAssertEqual(g.board[3, 0], .sealed, "another press does not seal it anew"); XCTAssertEqual(pair(g.board), []); XCTAssertEqual(g.neighbours, [Cell(2, 0)])
        XCTAssertEqual(rules.sealView(g.board, Cell(3, 0)), .apart)
        third(g, to: 0); XCTAssertTrue(g.neighbours.contains(Cell(4, 0)), "taken away again")
        let hole = try game(["..Ss.......-", "...........G"])
        shut(hole); third(hole, to: 180); XCTAssertEqual(pair(hole.board), [3, 4], "through a hole of the third page the two still face each other")
    }

    func testWaxOnTheRightAndOnTheThirdPage() throws {
        // (map, the third page folded in, then the book shut, the wax's map column, its letter, the mate's map column)
        for (map, folded, shuts, c, letter, mate) in [
            ("....s.......", false, true, 4, Tile.sealed, 3), ("....s.......", true, false, 4, .sealedOver, 11),
            ("...........s", true, true, 11, .sealedOver, 4), ("....-......s", true, true, 11, .sealedOver, 4),   // folding it in is a press already
        ] {
            let g = try game([map, "S.........G."])
            if folded { third(g, to: 180) }
            if shuts { g.setAngle(180) }
            XCTAssertEqual(g.board.grid[0][c], letter, map); XCTAssertEqual(rules.waxMate(g.board, c, letter), mate, map)
        }
        let g = try game(["....s.......", "S.........G."]); third(g, to: 180)
        XCTAssertEqual(pair(g.board), [], "shut on each other, those two are one layer to the left page")
        g.switchCrease(); XCTAssertEqual(pair(g.board), [0, 7], "in the third page's own view they are the pair")
        for (c, t, m) in [(3, Tile.sealed, 4), (3, .sealedOver, 11), (11, .sealed, 3), (11, .sealedOver, 4), (0, .sealedOver, 8), (7, .sealedOver, 8)] { XCTAssertEqual(rules.waxMate(g.board, c, t), m) }
    }

    /// `below`: the third page's wax folded onto the right page's square it is stuck to.
    func testTheSquareRightBelow() throws {
        let g = try game(["...........s", "S.........G."]); third(g, to: 180)
        XCTAssertEqual(g.board[4, 0], .sealedOver); XCTAssertEqual(rules.sealView(g.board, Cell(4, 0)), .below)
        XCTAssertEqual(rules.facts(g.board, Cell(4, 0), posture: .open, shade: [:], figure: g.char).sealView, .below)
        XCTAssertEqual(rules.facts(g.board, Cell(4, 0), posture: .closed, shade: [:], figure: g.char).sealView, .below)
        g.switchCrease(); XCTAssertEqual(rules.sealView(g.board, Cell(7, 0)), .holds)
        g.setAngle(0); g.switchCrease(); XCTAssertEqual(rules.sealView(g.board, Cell(11, 0)), .apart, "lying flat")
        XCTAssertNil(rules.sealView(g.board, Cell(4, 0)), "no wax on the mate")
    }

    func testPartedASealedStoneShadesAndPressesAgainAndNobodyMeetsThere() throws {
        let map = ["...s.......x", "S..........G"], g = try game(map)
        third(g, to: 180); XCTAssertGreaterThan(dark(g), 0); shut(g); XCTAssertEqual(dark(g), 0, "the wax shuts out the light")
        third(g, to: 0); XCTAssertGreaterThan(dark(g), 0, "its stone out in the open casts a shadow")
        third(g, to: 180); XCTAssertEqual(dark(g), 0)
        g.place(g.board, Cell(3, 0), angle: 0); XCTAssertFalse(g.setAngle(180).contains(.laidFlat), "the roof")
        let o = try game(map); shut(o); XCTAssertEqual(o.board[3, 0], .sealed)
        third(o, to: 180); o.place(o.board, Cell(3, 0), angle: 0)
        XCTAssertTrue(o.setAngle(180).contains(.laidFlat), "sealed to the right page, the third page's stone comes down as on any paper")
        // met: you on the wax, she on its mate
        let m = try game(["..Ss.......G"], reply: true); third(m, to: 180); m.setAngle(180)
        var b = m.board; b.her = Cell(4, 0)
        XCTAssertEqual(rules.meeting(b, Cell(3, 0), .open), .wax(hers: Cell(4, 0)))
        b.face = 0; XCTAssertNil(rules.meeting(b, Cell(3, 0), .open), "she on the right page: another square")
    }

    func testSealedToTheThirdPageTheRightPagesStoneShadesAsAnyStone() throws {
        let g = try game(["...s........", "S..........G"])
        third(g, to: 180); shut(g); XCTAssertEqual(g.board[3, 0], .sealedOver); XCTAssertEqual(pair(g.board), [3, 4])
        third(g, to: 0)
        var b = g.board; b[4, 0] = .stone   // a stone that came there later: one drawn there would show through the third page's paper and be the mate itself
        g.place(b, g.char, angle: 0)
        XCTAssertGreaterThan(dark(g), 0, "the square facing the wax now is not the one it is stuck to")
    }

    /// It is the wax that takes one at a time.
    func testPartedTheTwoSquaresTakeYouBothAtOnce() throws {
        var b = try Board(level: level(["..Ss.G......", "............"], reply: true)); b[3, 0] = .sealedOver
        b.face = 3; XCTAssertNotNil(rules.together(b, Cell(2, 0), Cell(3, 0), .open, [:]), "facing each other")
        b.face = 0; XCTAssertNil(rules.together(b, Cell(2, 0), Cell(3, 0), .open, [:]), "parted")
        XCTAssertTrue(rules.neighbours(b, Cell(2, 0), .open, [:]).contains(Cell(3, 0)), "and the step is not refused")
    }

    /// No level has one: left | right, and turned, left | third.
    func testTheSealInABookOfThreePagesThatTurnsOver() throws {
        for (map, face, c, letter, mate) in [(".s..........", 0, 1, Tile.sealed, 6), ("......s.....", 0, 6, .sealed, 1), (".s..........", 1, 1, .sealedOver, 10), ("..........s.", 1, 10, .sealed, 1)] {
            var b = try Board(level: level([map, "S.........G."], trifold: false)); b.face = face
            _ = rules.seal(&b)
            XCTAssertEqual(b.grid[0][c], letter, map); XCTAssertEqual(rules.waxMate(b, c, letter), mate, map); XCTAssertEqual(pair(b), [1, 6], map)
            b.face = 1 - face; XCTAssertEqual(pair(b), [], "\(map): not with the book turned over")
        }
    }

    /// You on the third page's wax, she on the right page's square it is stuck to; laid flat, their own crease between them.
    func testTakingTheThirdPagesCreaseCanBeTheMeeting() throws {
        let lv = level(["......G.WS..", "............"], reply: true), B = try XCTUnwrap(solver.chain(lv))
        let s = FoldState(c: 8, r: 0, a: 0, face: 0, g: 0, her: Cell(7, 0))
        for a in Solver.angles {
            guard case let .to(n) = solver.flapOf(B, s, a) else { return XCTFail("\(a)") }
            XCTAssertEqual([n.face, Int(n.a), n.c, n.her?.c], [2, 0, 4, 3], "on the way to \(a)")
            XCTAssertTrue(rules.isWin(B.world(n), Cell(n.c, n.r), .open))
        }
        let n = try XCTUnwrap(solver.solve(lv)); XCTAssertEqual(n.cost, 0); XCTAssertEqual(n.walk, 1, "one step, no turn")
        XCTAssertTrue(solver.survives(lv, n.steps))
        let best = try XCTUnwrap(solver.shortest(lv)); XCTAssertEqual(best.par, 0); XCTAssertEqual(best.steps, 1, "and in the other search")
        // and in the game
        let g = try FoldGame(level: lv); g.step(to: Cell(8, 0)); XCTAssertEqual(g.board.her, Cell(7, 0)); XCTAssertFalse(g.won)
        XCTAssertTrue(g.switchCrease().contains(.won)); XCTAssertEqual(g.tally.count, 0)
    }
}
