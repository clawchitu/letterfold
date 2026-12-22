import XCTest
@testable import FoldCore

/// A death lays the book flat for nothing (vol. 5, trifolds); taken back, the book leans again, and laying it flat costs its fold as ever (Opus's
/// review of #26). Folds are noted as the app notes them: `tally.rest(at:)` once the page has come to rest.
final class DeathUndoTests: XCTestCase {
    private func turn(_ g: FoldGame, to a: Double) -> [GameEvent] {
        g.pushUndo()
        let ev = g.setAngle(a)
        g.tally.rest(at: g.angle)
        return ev + g.rest()
    }
    private func died(_ ev: [GameEvent]) -> Bool { ev.contains(.laidFlat) }
    /// You at (0,0), under the stone at (7,0) once the page comes down, she out of the way; the page leans at 120°, one fold so far.
    private func leaning(_ map: [String], trifold: Bool = false, reply: Bool = true) throws -> FoldGame {
        let g = try FoldGame(level: Level(id: "t", map: map, trifold: trifold, reply: reply))
        g.step(to: Cell(0, 0))
        XCTAssertFalse(died(turn(g, to: 120))); XCTAssertEqual(g.tally, tally(1, 120))
        return g
    }
    private func tally(_ count: Int, _ rest: Double) -> FoldTally {
        var t = FoldTally(); for i in 0..<count { t.rest(at: i % 2 == 0 ? 90 : 0) }; t.rebase(rest); return t
    }
    private let two = [".S.....x", "......G."]

    func testTheFoldAfterAnUndoneDeathCounts() throws {
        for (map, trifold, reply) in [(two, false, true), ([".S.....x....", "......G....."], true, true), ([".S.....x....", "......G....."], true, false)] {
            let g = try leaning(map, trifold: trifold, reply: reply)
            XCTAssertTrue(died(turn(g, to: 180))); XCTAssertEqual(g.tally, tally(1, 0), "the fall itself costs nothing")
            g.undo(); XCTAssertEqual(g.angle, 120); XCTAssertEqual(g.tally, tally(1, 120))
            _ = turn(g, to: 0); XCTAssertEqual(g.tally.count, 2)
        }
    }

    /// Two deaths, a fold between them, all taken back: no fold is given back, and none is free afterwards.
    func testTwoDeathsUndone() throws {
        let g = try leaning(two)
        XCTAssertTrue(died(turn(g, to: 180)))
        g.pushUndo(); g.step(to: Cell(0, 0))
        _ = turn(g, to: 130); XCTAssertEqual(g.tally, tally(2, 130))
        XCTAssertTrue(died(turn(g, to: 180))); XCTAssertEqual(g.tally, tally(2, 0))
        g.undo(); XCTAssertEqual(g.angle, 130); XCTAssertEqual(g.tally, tally(2, 130))
        g.undo(); g.undo(); XCTAssertEqual(g.char, Cell(1, 0)); XCTAssertEqual(g.tally.count, 2)
        g.undo(); XCTAssertEqual(g.angle, 120); XCTAssertEqual(g.tally, tally(2, 120))
        _ = turn(g, to: 0); XCTAssertEqual(g.tally.count, 3)
    }

    /// Two deaths in a move that was saved once: the save is from before the first.
    func testTwoDeathsUnderOneSave() throws {
        let g = try leaning(two)
        g.pushUndo(); XCTAssertTrue(died(g.setAngle(180)))
        g.step(to: Cell(0, 0)); XCTAssertTrue(died(g.setAngle(180)))
        g.undo(); XCTAssertEqual(g.angle, 120); XCTAssertEqual(g.tally, tally(1, 120))
    }

    func testARestartAfterADeathUndone() throws {
        let g = try leaning(two)
        XCTAssertTrue(died(turn(g, to: 180)))
        _ = turn(g, to: 60); XCTAssertEqual(g.tally.count, 2)
        g.restart(); XCTAssertEqual(g.tally, tally(0, 0))
        g.undo(); XCTAssertEqual(g.tally, tally(2, 60), "the restart undone")
        g.undo(); g.undo(); XCTAssertEqual(g.angle, 120); XCTAssertEqual(g.tally, tally(2, 120), "and the death")
    }

    /// Ice on a trifold (no level has both): drowned at a rest, she starts again laid out flat, as after any death there (engine.js `die`). Without
    /// the third page the book stays where it leans.
    func testDrownedOnATrifold() throws {
        for (rows, trifold) in [(["S~.......G.."], true), (["S~.....G"], false)] {
            let g = try FoldGame(level: Level(id: "t", map: rows, trifold: trifold))
            g.step(to: Cell(1, 0)); g.pushUndo(); g.setAngle(120)
            let ev = g.rest()
            XCTAssertTrue(ev.contains(.drowned)); XCTAssertEqual(g.char, Cell(0, 0))
            XCTAssertEqual(died(ev), trifold); XCTAssertEqual(g.angle, trifold ? 0 : 120); XCTAssertEqual(g.board[1, 0], trifold ? .ice : .water)
        }
    }

    // MARK: every level with her

    private struct Dice: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s ^ (s >> 33) }
    }
    /// The angles that end in a death from here.
    private func fatal(_ g: FoldGame) throws -> [Double] {
        let scout = try FoldGame(level: g.level, config: g.config)
        return stride(from: 0.0, through: 180, by: 5).filter {
            scout.place(g.board, g.char, angle: g.angle, riding: g.rideSrc, herRiding: g.herRideSrc)
            return $0 != g.angle && died(scout.setAngle($0) + scout.rest())
        }
    }
    /// One move of the solver's path: a step, or the hinge brought to (face, angle), the crease changed where it must be.
    private func go(_ g: FoldGame, to s: Solver.Step, _ detour: () throws -> Void) rethrows {
        func hinge(_ a: Double) throws { try detour(); if a != g.angle { _ = turn(g, to: a) } }
        func crease() { g.pushUndo(); g.switchCrease() }
        try detour()
        if s.face == g.face && s.angle == g.angle { g.pushUndo(); g.step(to: s.cell); return }
        if s.face == g.face { try hinge(s.angle); return }
        if g.face != 2 { crease() }
        if s.face != 2 { try hinge(s.face == 3 ? 180 : 0); crease() }
        try hinge(s.angle)
    }

    /// The shortest solution of every level, with deaths thrown in and taken back at random: never fewer folds than without them.
    func testDyingNeverSavesAFold() throws {
        let pack = try LevelPack.bundled(), solver = Solver(pack.config)
        var dice = Dice(s: 20), all = 0, fromALean = 0
        for lv in pack.levels where lv.isReply {
            let best = try XCTUnwrap(solver.shortest(lv), lv.id)
            for run in 0..<12 {
                let g = try FoldGame(level: lv, config: pack.config)
                for s in best.path.dropFirst() {
                    try go(g, to: s) {
                        guard run > 0, Bool.random(using: &dice), let a = try fatal(g).randomElement(using: &dice) else { return }
                        let was = (g.board, g.char, g.angle, g.tally.count)
                        if g.angle > 0 { fromALean += 1 }
                        XCTAssertTrue(died(turn(g, to: a)), lv.id); all += 1
                        var moves = 1
                        while Bool.random(using: &dice) {   // some way into the new try, perhaps to another death
                            if let n = g.neighbours.randomElement(using: &dice), Bool.random(using: &dice) { g.pushUndo(); g.step(to: n) }
                            else { _ = turn(g, to: Double(Int.random(in: 0...36, using: &dice) * 5)) }
                            moves += 1
                            if g.won { break }
                        }
                        for _ in 0..<moves { g.takeBack() }   // not `undo`: that may go back further, past ice she would drown in
                        XCTAssertEqual(g.board, was.0, lv.id); XCTAssertEqual(g.char, was.1, lv.id); XCTAssertEqual(g.angle, was.2, lv.id)
                        XCTAssertGreaterThanOrEqual(g.tally.count, was.3, lv.id)
                    }
                }
                XCTAssertTrue(g.won, "\(lv.id), run \(run)")
                if run == 0 { XCTAssertEqual(g.tally.count, best.par, lv.id) } else { XCTAssertGreaterThanOrEqual(g.tally.count, best.par, "\(lv.id), run \(run)") }
            }
        }
        print("deaths undone: \(all), \(fromALean) of them with the book not flat")
        XCTAssertGreaterThan(fromALean, 0)
    }
}
