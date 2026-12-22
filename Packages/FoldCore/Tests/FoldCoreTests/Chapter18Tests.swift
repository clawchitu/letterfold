import XCTest
@testable import FoldCore

/// Vol. 5 ch. 18 「渡」 (fold-proto design-ch18.md §1): the hinge moves one of you and not the other. Small boards, a rule each; the
/// chapter's own levels are in TraceReplayTests, so a level can be swapped without touching this file.
final class Chapter18Tests: XCTestCase {
    private let rules = Rules()
    private let solver = Solver()
    private func level(_ map: [String], lamp: String? = nil) -> Level { Level(id: "t", map: map, lamp: lamp, reply: true) }
    private func game(_ map: String..., lamp: String? = nil) throws -> FoldGame { try FoldGame(level: level(map, lamp: lamp)) }
    private func rolled(_ events: [GameEvent]) -> [Rules.Roll] { events.flatMap { e -> [Rules.Roll] in if case let .rolled(r) = e { return r }; return [] } }

    /// A loose stone on her page stops in front of her, for as long as she stands there.
    func testSheIsABrake() throws {
        let g = try game("S.......", ".....G.r")
        g.step(to: Cell(1, 0)); XCTAssertEqual(g.her, Cell(4, 1))
        XCTAssertEqual(rolled(g.setAngle(120)).map(\.to), [Cell(6, 1)])
        XCTAssertEqual(rolled(g.setAngle(0)).map(\.to), [Cell(5, 1)])
        XCTAssertEqual(rolled(g.setAngle(120)), [], "in front of her")
        g.step(to: Cell(1, 1)); g.step(to: Cell(1, 0))
        XCTAssertEqual(g.her, Cell(4, 0), "she was at the bottom edge and waited, then went up")
        XCTAssertEqual(rolled(g.setAngle(0)).map(\.to), [Cell(4, 1)], "she stepped aside")
    }

    /// On ice it does not reach her either: it breaks through the last square before her.
    func testSheStopsASlidingStone() throws {
        var b = try Board(level: level(["S.......", "....~~~r"]))
        b.her = Cell(5, 1)
        XCTAssertEqual(rules.roll(&b, fig: b.start).map(\.to), [Cell(6, 1)])
    }

    /// The solver keeps one grid per place she can hold a stone from; on your page she holds none.
    func testTheSolverRollsWithHer() throws {
        let B = GridChain(try Board(level: level(["S.....r.", "......G."])), rules), you = Cell(0, 0)
        let free = B.roll(0, 0, you, her: Cell(6, 1))
        XCTAssertNotEqual(free, 0)
        XCTAssertEqual(B.roll(0, 0, you, her: Cell(5, 0)), 0)
        XCTAssertEqual(B.roll(0, 0, you, her: Cell(2, 0)), free)
        XCTAssertEqual(B.table[free].her, Cell(6, 1), "the grid is the stones', wherever she stood")
    }

    /// The page at rest melts what is under her. On water a shadow holds her while the page moves, and lets her go down
    /// when it rests; ice that a shadow keeps is ground.
    func testRestMeltsUnderHer() throws {
        let g = try game("S.......", ".....G~.", lamp: "L")
        g.setAngle(100)
        g.step(to: Cell(0, 1)); XCTAssertEqual(g.her, Cell(5, 1))
        XCTAssertFalse(g.rest().contains(.herFell(.melt)), "she stands on paper")
        let h = try game(".S......", ".....G~.", lamp: "L")
        h.step(to: Cell(0, 0)); XCTAssertEqual(h.her, Cell(6, 1))
        h.setAngle(100)
        XCTAssertEqual(h.her, Cell(6, 1), "moving, it holds her")
        XCTAssertTrue(h.rest().contains(.herFell(.melt)))
        XCTAssertEqual([h.char, h.her], [Cell(1, 0), Cell(5, 1)])
    }

    /// plan-1.2.md D10: under the left lamp the shadows lie on her page, and the page is held where she can reach them. The first board
    /// 18-1 had: 30° and 50° off the table, one window each.
    func testLockWindowForHerShadow() throws {
        let g = try game("x.....xx", "-x...--G", "....-.xx", "S-x.....", lamp: "L")
        func windows(without her: Bool = false) -> [LockWindow] {
            var b = g.board
            if her { b.her = nil }
            return rules.lockWindows(b, from: g.char)
        }
        func window(_ a: Double) -> [LockWindow] { windows().filter { $0.lo <= a && a <= $0.hi } }
        XCTAssertEqual(windows(without: true), [], "you reach none of them")
        XCTAssertEqual(window(150).map(\.cells), [[Cell(6, 1)]])
        XCTAssertEqual(window(130), [], "that shadow is still two squares from her")
        g.setAngle(window(150)[0].mid)
        while g.her != Cell(6, 1) {
            guard let to = [Cell(1, 3), Cell(0, 2), Cell(1, 2)].first(where: { g.path(to: $0)?.count == 1 && $0.c != g.char.c }) else { return XCTFail("no way to call her") }
            g.step(to: to)
        }
        XCTAssertEqual(window(130).map(\.cells), [[Cell(5, 1)]])
        g.setAngle(window(130)[0].mid)
        XCTAssertEqual(g.her, Cell(5, 1), "it carried her there")
    }

    /// Two lamps, two shadows on gaps: one within your reach and one within hers is a lock.
    func testTheLockCountsBothReaches() throws {
        var b = try Board(level: level(["S-.....x", "xxxxxxxx", "x.....-G"], lamp: "LR"))
        let both = rules.lockWindows(b, from: b.start).first { Set($0.cells) == [Cell(1, 0), Cell(6, 2)] }
        XCTAssertNotNil(both)
        b.her = nil
        XCTAssertNil(rules.lockCells(b, from: b.start, both!.mid))
    }

    /// No volume 5 level turns a third page over, but the turn is judged for her as for you (fold-proto engine.js flip, check.js flipOf).
    func testTheTurnCrushesHer() throws {
        for (third, dies) in [("....", false), ("xxxx", true)] {
            let g = try game("S...........", ".G......" + third)
            g.setAngle(180)
            let ev = g.flip()
            XCTAssertEqual(ev.contains(.herFell(.stone)), dies)
            XCTAssertEqual(g.her, Cell(1, 1)); XCTAssertEqual(g.board.face, dies ? 0 : 1)
            let B = GridChain(try Board(level: g.level), rules)
            switch solver.flipOf(B, FoldState(c: 0, r: 0, a: 180, face: 0, g: 0, her: Cell(1, 1))) {
            case .crushed: XCTAssertTrue(dies)
            case let .to(n): XCTAssertFalse(dies); XCTAssertEqual(n.her, Cell(1, 1))
            case .notAllowed: XCTFail("it can be turned")
            }
        }
    }

    /// Asked from where she stands, not from where she began (step C1 asks it on her levels).
    func testCanStillWinKnowsHer() throws {
        let lv = level(["S.x.x..G", "xxx..x.."])
        var b = try Board(level: lv)
        XCTAssertTrue(solver.canStillWin(lv, board: b, from: b.start, angle: 0), "shut the book")
        XCTAssertTrue(solver.canStillWin(lv, from: b.start, angle: 0, closedOnce: false))
        b.her = Cell(4, 1)   // walled in, two stacks away from you
        XCTAssertFalse(solver.canStillWin(lv, board: b, from: b.start, angle: 0))
        XCTAssertFalse(solver.canStillWin(lv, from: b.start, angle: 0, closedOnce: false, her: b.her))
    }

    /// The readers of the earlier chapters: for them the hinge moves only you, the cranes carry only you.
    func testTheReadersWhoLeaveHerBehind() throws {
        let ferry = level(["x.....xx", "-x...--G", "....-.xx", "S-x....."], lamp: "L")
        XCTAssertNotNil(solver.solve(ferry))
        XCTAssertNil(solver.solve(ferry, options: Solver.Options(noHerRide: true)))
        XCTAssertEqual(solver.report(ferry, withDifficulty: false).needsHerRide, true)
        XCTAssertNil(solver.report(ferry, withDifficulty: false).needsHerFly, "no crane, no question")
    }
}
