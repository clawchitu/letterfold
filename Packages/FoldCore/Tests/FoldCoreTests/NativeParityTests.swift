import XCTest
@testable import FoldCore

/// Where the native solver or game once disagreed with the prototype, one test each. The names are the prototype's (fold-proto
/// tools/test.js, 2026-12-22; docs/plan-1.2.md §1.4). SolverEngineParityTests and TraceReplayTests cover the rest of the ground.
final class NativeParityTests: XCTestCase {
    let solver = Solver(.standard)

    private func level(_ id: String) throws -> Level { try XCTUnwrap(LevelPack.bundled().levels.first { $0.id == id }, id) }
    /// A solver state and the game standing in it.
    private func both(_ lv: Level, _ s: FoldState, pressed: Bool = false) throws -> (GridChain, FoldState, FoldGame) {
        let B = try XCTUnwrap(solver.chain(lv)), g = try FoldGame(level: lv)
        var s = s
        if pressed { s.g = B.press(0, s.face) }
        g.place(B.world(s), Cell(s.c, s.r), angle: s.a)
        return (B, s, g)
    }
    private func fell(_ ev: [GameEvent]) -> Bool { ev.contains { if case .fell = $0 { return true }; return false } }

    // MARK: the solver

    /// D2 (15-2): the press crushed the ice under you; the shut book holds you, however it wobbles, until it opens.
    func testShutWobbleHolds() throws {
        let (B, s, g) = try both(Level(id: "t", map: ["Sx....~."]), FoldState(c: 6, r: 0, a: 180), pressed: true)
        XCTAssertEqual(B.world(s)[6, 0], .empty)
        XCTAssertFalse(fell(g.setAngle(160) + g.setAngle(180)))
        XCTAssertEqual(solver.move(B, s, 165).map { Cell($0.c, $0.r) }, Cell(6, 0), "the solver holds too")
        XCTAssertTrue(fell(g.setAngle(150)), "it opens: nothing under you")
        XCTAssertNil(solver.move(B, s, 150))
    }

    /// D3: one press per shutting. Moving a shut book prints nothing more.
    func testNoRepressShutToShut() throws {
        let B = try XCTUnwrap(solver.chain(Level(id: "t", map: ["S..I-...", "...-....", "...-...."])))
        let shut = try XCTUnwrap(solver.move(B, solver.startOf(B), 165)), on = try XCTUnwrap(solver.move(B, shut, 180))
        XCTAssertNotEqual(shut.g, 0)
        XCTAssertEqual(on.g, shut.g)
        XCTAssertEqual(try ["print", "over"].map { solver.solve(try level($0), angles: Solver.steps15)?.cost }, [3, 5],
                       "no level is cheaper in 15° steps for a press that is not there")
    }

    /// N1: the stone whose shadow began to carry you goes on carrying you, wherever the hinge rests on the way.
    func testAPauseKeepsTheShadow() throws {
        let (B, s, g) = try both(Level(id: "t", map: ["S..-xx.."]), FoldState(c: 3, r: 0, a: 110))
        let straight = try XCTUnwrap(solver.move(B, s, 140)), paused = try XCTUnwrap(solver.move(B, XCTUnwrap(solver.move(B, s, 125)), 140))
        XCTAssertEqual(paused.c, straight.c)
        g.setAngle(125); g.rest(); g.setAngle(140)
        XCTAssertEqual(g.char.c, straight.c)
    }

    /// N2 (16-5 river): the press crushed the ice under you; as the book opens, the shadow that lies there catches you.
    func testTheOpeningShadowCatches() throws {
        let (B, s, g) = try both(Level(id: "t", map: ["Sx.--.~."], lamp: "L"), FoldState(c: 6, r: 0, a: 180), pressed: true)
        XCTAssertEqual(B.world(s)[6, 0], .empty)
        XCTAssertFalse(fell(g.setAngle(150)))
        XCTAssertEqual(solver.move(B, s, 150).map { Cell($0.c, $0.r) }, g.char)
    }

    /// N3: a shadow brings you to the letter in mid-turn: that is the win, whatever the turn would have done after it.
    func testArrivingInMidTurnWins() throws {
        let (B, s, g) = try both(Level(id: "t", map: ["--G-.x.x", "....S..."]), FoldState(c: 3, r: 0, a: 100))
        XCTAssertTrue(g.setAngle(180).contains(.won))
        let n = try XCTUnwrap(solver.move(B, s, 180), "the stone at (5,0) comes down on the letter, but you have won by then")
        XCTAssertTrue(solver.rules.isWin(B.world(n), Cell(n.c, n.r), .closed))
    }

    /// N4 (12-1 home): the third page is refused where it would come down on you, not where it starts: before that you ride, and may fall.
    func testRideThenTheThirdPageStops() throws {
        let (B, s, g) = try both(Level(id: "t", map: ["S----x--.-x-"], trifold: true), FoldState(c: 3, r: 0, a: 110, face: 2))
        XCTAssertTrue(fell(g.setAngle(180)))
        guard case .dead = solver.outcome(B, s, 180) else { return XCTFail("a death, not a refusal: \(solver.outcome(B, s, 180))") }
        let (B2, on, g2) = try both(Level(id: "t", map: ["S----x--.-.-"], trifold: true), FoldState(c: 6, r: 0, a: 110, face: 2))
        XCTAssertEqual(g2.setAngle(180).filter { $0 == .flapRefused(.stone) }.count, 1)
        XCTAssertEqual(g2.angle, 150)
        guard case .refused = solver.outcome(B2, on, 180) else { return XCTFail("standing on its paper over a stone: refused") }
    }

    /// Not a sampled angle: a page let go at 103° (a shadow lock) is turned on from there in the game's sub-steps, the last one shorter.
    func testTheSolverStartsFromAnyAngle() throws {
        for id in ["shadow", "rideBack", "river"] {
            let lv = try level(id), B = try XCTUnwrap(solver.chain(lv)), g = try FoldGame(level: lv), w = B.base
            for r in 0..<w.h { for c in 0..<8 { for a0 in [97.9, 103, 123.4] where w[c, r].isFloor || solver.rules.shadows(w, a0)[Cell(c, r)] != nil {
                for a1 in Solver.angles where a1 != 180 {
                    g.place(w, Cell(c, r), angle: a0)
                    let died = fell(g.setAngle(a1) + g.rest()), n = solver.move(B, FoldState(c: c, r: r, a: a0), a1)
                    XCTAssertEqual(n.map { Cell($0.c, $0.r) }, died ? nil : g.char, "\(id) \(c),\(r) \(a0)° → \(a1)°")
                }
            } } }
        }
    }

    // MARK: the game

    /// N6, issue #7 (12-2 hole): the third page folded over the letter, you on top of it, is not a win. By two turns and four steps
    /// it was one, in the third page's own view, on a level that takes three turns.
    func testTheThirdPageOverTheLetterIsNoWin() throws {
        // left, left, crease, shut, crease, down, left, crease
        let h = try FoldGame(level: level("hole"))
        func walk(_ dc: Int, _ dr: Int) {
            let q = { (c: Cell) in h.posture == .closed ? h.rules.proj(c.c) : c.c }, at = h.char
            guard let n = h.neighbours.first(where: { q($0) == q(at) + dc && $0.r == at.r + dr }) else { return XCTFail("no step (\(dc),\(dr)) from \(at)") }
            h.step(to: n)
        }
        walk(-1, 0); walk(-1, 0)
        XCTAssertNil(h.creaseBlock); h.switchCrease(); h.setAngle(180); h.switchCrease()
        walk(0, 1); walk(-1, 0)
        XCTAssertFalse(h.won)
        XCTAssertFalse(h.switchCrease().contains(.won))
        XCTAssertFalse(h.won)
        // and the plain case: you on the third page, folded over the letter on the right page
        let m = try FoldGame(level: Level(id: "t", map: ["----G------S"], trifold: true))
        m.switchCrease()
        XCTAssertFalse(m.setAngle(180).contains(.goalInReach), "nobody walks in that view: no path has opened either")
        XCTAssertFalse(m.won)
    }

    /// D9: a walk ends at the first step that is refused; it does not try the squares after it. (On these levels only a win refuses one.)
    func testWalkStopsAtTheFirstRefusedStep() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S.G..---"]))
        g.place(g.board, g.board.start, angle: 0)
        XCTAssertEqual(g.walk(to: Cell(3, 0)), [.stepped(to: Cell(1, 0)), .stepped(to: Cell(2, 0)), .won])
    }

    // MARK: the rest an undo owes (issue #4)

    /// 13-3: on the ice at (1,0), lean to 105°, on to 120° before the pause is over, undo. At 105° the page has never rested, and the
    /// ice under her must not hold for good: the rest is owed there (takeBack), and as it would drown her, the undo goes back to flat.
    func testUndoOwesTheRestThatNeverCame() throws {
        let g = try FoldGame(level: level("shade"))
        g.walk(to: Cell(1, 0)); XCTAssertEqual(g.char, Cell(1, 0)); XCTAssertEqual(g.board[1, 0], .ice)
        g.pushUndo(); g.setAngle(105); XCTAssertEqual(g.restDue(), .afterPause)
        g.pushUndo(); g.setAngle(120)
        g.takeBack()
        XCTAssertEqual(g.angle, 105)
        XCTAssertEqual(g.restDue(afterUndo: true), .afterPause)
        g.pushUndo(); g.setAngle(120)
        g.undo()
        XCTAssertEqual(g.angle, 0); XCTAssertEqual(g.char, Cell(1, 0)); XCTAssertFalse(g.canUndo)
        g.setAngle(105)
        XCTAssertTrue(g.rest().contains(.drowned))
    }

    /// The same when the finger takes the page during the pause and the drag is called off.
    func testACancelledDragOwesTheRest() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S~.--..x", "---Gx---"]))
        g.pushUndo(); g.setAngle(110)
        g.pushUndo(); g.setAngle(140); g.takeBack()
        XCTAssertEqual(g.restDue(afterUndo: true), .afterPause)
        XCTAssertEqual(g.rest().first, .melted([Cell(1, 0)]))
        g.pushUndo(); g.setAngle(140); g.takeBack()
        XCTAssertEqual(g.restDue(afterUndo: true), .none, "it has rested here by now")
    }

    /// Not every undo owes one. She stands on a shadow over water at an angle that has had its rest; another rest would drown her.
    func testUndoDoesNotRestTwice() throws {
        // (1,0) is lit at 105° and melts; at 120° the shadow of (7,0) lies on column 2, at 140° on column 1
        let map = ["S~~-...x", "...G...."]
        for waits in [true, false] {   // the rest at 140° melts something (it is called after the pause), or nothing (the app is told so at once)
            let g = try FoldGame(level: Level(id: "t", map: map))
            g.setAngle(105); g.rest()
            XCTAssertEqual(g.board[1, 0], .water)
            if waits { var b = g.board; b.grid[0][2] = .ice; g.place(b, g.char, angle: 105) }
            g.setAngle(140)
            XCTAssertEqual(g.restDue(), waits ? .afterPause : .none)
            if waits { g.rest() }
            XCTAssertEqual(g.board[2, 0], .water)
            g.pushUndo(); XCTAssertNotEqual(g.step(to: Cell(1, 0)), [.blocked], "onto the shadow")
            g.pushUndo(); XCTAssertNotEqual(g.step(to: Cell(0, 0)), [.blocked])
            g.undo()
            XCTAssertEqual(g.char, Cell(1, 0)); XCTAssertEqual(g.board[1, 0], .water)
            XCTAssertEqual(g.restDue(afterUndo: true), .none)
        }
    }
}
