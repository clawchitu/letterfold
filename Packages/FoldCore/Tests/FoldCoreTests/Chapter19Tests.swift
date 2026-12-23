import XCTest
@testable import FoldCore

/// Vol. 5 ch. 19 「封」 (fold-proto design-ch19.md §1): the first press seals wax to the square facing it. Small boards, a rule each; the
/// chapter's own levels are in TraceReplayTests, so a level can be swapped without touching this file.
final class Chapter19Tests: XCTestCase {
    private let rules = Rules()
    private func board(_ map: String..., lamp: String? = nil) throws -> Board { try Board(level: Level(id: "t", map: map, lamp: lamp, reply: true)) }
    /// A game on `map` whose book has been shut once and lies open again, with the two of you where the test wants you.
    private func sealed(_ map: [String], you: Cell, her: Cell, lamp: String? = nil) throws -> FoldGame {
        let g = try FoldGame(level: Level(id: "t", map: map, lamp: lamp, reply: true))
        var b = g.board
        rules.stamp(&b); b.her = her
        g.place(b, you, angle: 0)
        return g
    }

    // MARK: the seal

    /// The first press does all it would have done, and only then seals: here the wet ink fills the hole that the wax then sticks to.
    func testSealIsLastInThePress() throws {
        var b = try board("S..s-I..", ".g...x..", "......G.")
        let first = rules.stamp(&b)
        XCTAssertEqual(first.map(\.kind).last, .seal)
        XCTAssertEqual(Set(first.map(\.kind)), [.bleed, .seal])
        XCTAssertEqual(first.last?.cells, [Cell(3, 0), Cell(4, 0)])
        XCTAssertEqual(b[3, 0], .sealed); XCTAssertEqual(b[4, 0], .wetInk)
        XCTAssertEqual(rules.bridge(b, Cell(3, 0)), Cell(4, 0))
        XCTAssertFalse(rules.stamp(&b).contains { $0.kind == .seal }, "once")

        var c = try board("S.g..x..", "..s..g..", "..x...G.")
        XCTAssertEqual(rules.stamp(&c).map(\.kind), [.glue, .seal])
    }

    /// What the app hears: a stamp among the others, and an undo brings the soft wax back.
    func testTheGameSeals() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S..s....", "......G."], reply: true))
        g.pushUndo()
        XCTAssertTrue(g.setAngle(180).contains(.stamped(.init(kind: .seal, cells: [Cell(3, 0), Cell(4, 0)]))))
        g.setAngle(0)
        XCTAssertFalse(g.setAngle(180).contains { if case .stamped = $0 { return true }; return false })
        XCTAssertTrue(g.undo())
        XCTAssertEqual(g.board[3, 0], .wax); XCTAssertNil(rules.bridge(g.board, Cell(3, 0)))
    }

    /// Letting her be crushed does not buy a seal: the press that kills her does nothing, the letter starts again (review of #18, 19-5 as it was).
    func testACrushDoesNotSeal() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["--G.-x.-", ".s-.x.x-", "--x-..Sx", ".----..-"], reply: true))
        let ev = g.setAngle(180)
        XCTAssertTrue(ev.herDeath == .stone); XCTAssertEqual(ev.filter { $0 == .laidFlat }.count, 1)
        XCTAssertFalse(ev.contains { if case .stamped = $0 { return true }; return false })
        XCTAssertEqual(g.board[1, 1], .wax); XCTAssertEqual(g.angle, 0)
        // the rest of that way, each step taken, now with an open book and soft wax
        func walk(_ way: [Cell]) { for n in way { XCTAssertEqual(g.step(to: n).first, .stepped(to: n)); XCTAssertEqual(g.char, n) } }
        walk([Cell(6, 3), Cell(6, 2)])
        g.setAngle(0)
        walk([Cell(6, 3), Cell(5, 3), Cell(5, 2), Cell(5, 1), Cell(5, 2), Cell(4, 2), Cell(5, 2), Cell(5, 3)])
        XCTAssertFalse(g.won)
    }

    // MARK: the five exceptions

    /// The first press comes down on the wax as on any paper; after it that stack is the one safe roof, for you and for her.
    func testSealedStackNeverPresses() throws {
        let map = ["S.s..x..", "......G."]
        let soft = try FoldGame(level: Level(id: "t", map: map, reply: true))
        soft.step(to: Cell(1, 0)); soft.step(to: Cell(2, 0))
        XCTAssertTrue(soft.setAngle(180).contains(.fell(crushed: true)))
        let you = try sealed(map, you: Cell(2, 0), her: Cell(7, 1))
        XCTAssertFalse(you.setAngle(180).contains(.fell(crushed: true))); XCTAssertEqual(you.char, Cell(2, 0))
        let hers = try sealed(map, you: Cell(0, 1), her: Cell(2, 0))
        XCTAssertFalse(hers.setAngle(180).herDeath == .stone); XCTAssertEqual(hers.her, Cell(2, 0))
    }

    func testSealedStoneCastsNoShadow() throws {
        for (row, lamp) in [("S.s..x..", "R"), ("S.x..s..", "L")] {
            var b = try board(row, "......G.", lamp: lamp)
            XCTAssertFalse(rules.shadows(b, 130).isEmpty)
            rules.stamp(&b)
            XCTAssertTrue(rules.shadows(b, 130).isEmpty, lamp)
        }
    }

    func testNothingComesIntoASealedPair() throws {
        // a crane does not land on the wax
        var crane = try board("Ss.-..h.", "......G.")
        rules.stamp(&crane); rules.stamp(&crane)
        XCTAssertEqual(crane[6, 0], .crane)
        // ink does not bleed into the hole the wax is stuck to: it dries around it
        var ink = try board("S..s-...", "......G.")
        rules.stamp(&ink); ink[5, 0] = .wetInk
        XCTAssertEqual(rules.bleed(&ink).cells, [])
        // a loose stone stops before it, rolling or sliding
        var roll = try board("S.s.-.r.", "......G.")
        rules.stamp(&roll)
        XCTAssertEqual(rules.roll(&roll, fig: nil), [])
        var slide = try board("S.s.-~~r", "......G.")
        rules.stamp(&slide)
        XCTAssertEqual(rules.roll(&slide, fig: nil).map(\.to), [Cell(6, 0)])
    }

    // MARK: across the crease

    /// Sealed, the pair is one square: you step across it with the book open, and she answers one step towards the crease.
    func testAcrossTheWax() throws {
        let soft = try board("S.s.....", ".......G")
        XCTAssertFalse(rules.neighbours(soft, Cell(2, 0), .open, [:]).contains(Cell(5, 0)), "wax is paper until the press")
        let g = try sealed(["S.s.....", ".......G"], you: Cell(2, 0), her: Cell(7, 1))
        XCTAssertEqual(g.step(to: Cell(5, 0)), [.stepped(to: Cell(5, 0)), .herStepped(to: Cell(6, 1))])
        XCTAssertTrue(g.neighbours.contains(Cell(2, 0)), "and back")
        // the square it is stuck to is a stone: no way across
        let stone = try sealed(["S.s..x..", ".......G"], you: Cell(2, 0), her: Cell(7, 1))
        XCTAssertFalse(stone.neighbours.contains(Cell(5, 0)))
        XCTAssertTrue(rules.sealedAt(stone.board, Cell(5, 0))); XCTAssertNil(rules.bridge(stone.board, Cell(2, 0)))
    }

    /// The step towards the crease is the step across, unless there is a square beside you to go to.
    func testStepTowardsTheCrease() throws {
        let g = try sealed(["S.s-....", ".......G"], you: Cell(2, 0), her: Cell(7, 1))
        XCTAssertEqual(g.neighbour(dc: 1, dr: 0), Cell(5, 0))
        XCTAssertEqual(g.step(dc: 1, dr: 0).first, .stepped(to: Cell(5, 0)))
        XCTAssertEqual(g.neighbour(dc: -1, dr: 0), Cell(4, 0), "paper beside you comes first")
        XCTAssertEqual(g.step(dc: 0, dr: -1), [.blocked])
        // shut, dc counts stacks: a refused one must not become the step the other way
        let shut = try sealed(["S....x..", ".......G"], you: Cell(6, 0), her: Cell(7, 1))
        shut.setAngle(180)
        XCTAssertNil(shut.neighbour(dc: 1, dr: 0))
        XCTAssertEqual(shut.step(dc: 1, dr: 0), [.blocked]); XCTAssertEqual(shut.char, Cell(6, 0))
    }

    /// She waits before what lies beside her, half of a sealed pair or not.
    func testSheWaitsInASealedPair() throws {
        let g = try sealed(["S.s.x...", "......G."], you: Cell(1, 1), her: Cell(5, 0))
        XCTAssertEqual(g.step(to: Cell(2, 1)).last, .herWaited(facing: Cell(4, 0), why: .stone))
    }

    // MARK: one at a time

    /// The same beat: the step is refused, nobody moves, nobody dies.
    func testTogetherRefusedNotFatal() throws {
        let map = ["S..s....", "......G."]
        let g = try sealed(map, you: Cell(2, 0), her: Cell(5, 0))
        let no = [GameEvent.refusedTogether(yours: Cell(3, 0), hers: Cell(4, 0))]
        XCTAssertFalse(g.neighbours.contains(Cell(3, 0)))
        XCTAssertEqual(g.step(to: Cell(3, 0)), no)
        XCTAssertEqual(g.step(dc: 1, dr: 0), no)
        XCTAssertEqual([g.char, g.her], [Cell(2, 0), Cell(5, 0)]); XCTAssertEqual(g.trail, [Cell(2, 0)])
        XCTAssertEqual(rules.stepBlock(g.board, g.char, 1, 0, .open, [:])?.why, .together)
        // her answer would land elsewhere: you go in
        let free = try sealed(map, you: Cell(2, 0), her: Cell(6, 0))
        XCTAssertEqual(free.step(to: Cell(3, 0)).first, .stepped(to: Cell(3, 0)))
        // she is in already: you arrive, and she steps across to you
        let first = try sealed(map, you: Cell(2, 0), her: Cell(4, 0))
        XCTAssertEqual(first.step(to: Cell(3, 0)), [.stepped(to: Cell(3, 0)), .herStepped(to: Cell(3, 0)), .met(.square), .won])
    }

    /// The wax is the reason only where the way is open: at a sealed stone it is the stone, whatever she would do.
    func testASealedStoneIsAStone() throws {
        let g = try sealed(["S..sx...", "......G."], you: Cell(5, 0), her: Cell(2, 0))
        XCTAssertEqual(g.step(dc: -1, dr: 0), [.blocked])
        XCTAssertEqual(rules.stepBlock(g.board, g.char, -1, 0, .open, [:])?.why, .stone)
    }

    /// The way is found while she is elsewhere, and refused when you get there.
    func testAWalkStopsAtTheWax() throws {
        let g = try sealed(["S..s....", "......G."], you: Cell(1, 0), her: Cell(6, 0))
        XCTAssertEqual(g.walk(to: Cell(3, 0)), [.stepped(to: Cell(2, 0)), .herStepped(to: Cell(5, 0)), .refusedTogether(yours: Cell(3, 0), hers: Cell(4, 0))])
        XCTAssertEqual(g.char, Cell(2, 0))
        // the wax on the way, not at its end: the rest of the way is not tried
        let on = try sealed(["S..s....", "---.--G."], you: Cell(1, 0), her: Cell(6, 0))
        XCTAssertEqual(on.walk(to: Cell(3, 1))?.last, .refusedTogether(yours: Cell(3, 0), hers: Cell(4, 0)))
        XCTAssertEqual(on.char, Cell(2, 0))
    }

    /// No way there at all this beat: the wax is the reason named, before the walls that are just as near.
    func testTheWaxIsNamedFirst() throws {
        let g = try sealed(["xx-x....", "S..s...."], you: Cell(2, 1), her: Cell(5, 1))
        XCTAssertNil(g.path(to: Cell(3, 1)))
        XCTAssertEqual(rules.pathBlock(g.board, from: g.char, to: Cell(3, 1), .open, [:]), Rules.Blocker(.together, 3, 1))
        // a stone just as near the square asked for
        let tie = try sealed(["..x.....", "S..s..G."], you: Cell(2, 1), her: Cell(5, 1))
        XCTAssertEqual(rules.pathBlock(tie.board, from: tie.char, to: Cell(3, 0), .open, [:])?.why, .together)
    }

    /// The wax refuses your steps, not hers. The shadow on the gap (3, 2) is beside you, but the wax would take you both, so you do not
    /// reach it from here; she does, over the wax of the top row, and for her the angle is held.
    func testTheLockForHerIsNotRefused() throws {
        let g = try sealed(["S..s....", "...x....", "...-sGx."], you: Cell(0, 0), her: Cell(5, 2)), b = g.board, a = 100.0
        let sh = rules.shadows(b, a)
        XCTAssertEqual(rules.gapShadows(b, a), [Cell(3, 2)])
        XCTAssertFalse(rules.reachable(b, from: g.char, .standing, sh).contains(Cell(3, 2)))
        XCTAssertEqual(rules.lockCells(b, from: g.char, a), [Cell(3, 2)])
    }

    // MARK: meeting

    func testWinIsYouOnWaxSheOnMate() throws {
        let map = ["S..s....", "........"]
        let g = try sealed(map, you: Cell(3, 1), her: Cell(4, 0))
        XCTAssertEqual(g.step(to: Cell(3, 0)), [.stepped(to: Cell(3, 0)), .herWaited(facing: Cell(4, -1), why: .edge), .met(.wax(hers: Cell(4, 0))), .won])
        // the other way round is a pass
        let pass = try sealed(map, you: Cell(4, 1), her: Cell(3, 0))
        pass.step(to: Cell(4, 0))
        XCTAssertEqual([pass.char, pass.her], [Cell(4, 0), Cell(3, 0)]); XCTAssertFalse(pass.won)
        // and from there you change places through it: now you are on the wax
        XCTAssertEqual(pass.step(to: Cell(3, 0)), [.stepped(to: Cell(3, 0)), .herStepped(to: Cell(4, 0)), .met(.wax(hers: Cell(4, 0))), .won])
        // soft wax joins nobody
        var soft = try board(map[0], map[1]); soft.her = Cell(4, 0)
        XCTAssertFalse(rules.isWin(soft, Cell(3, 0), .open))
        XCTAssertEqual(rules.meeting(soft, Cell(3, 0), .closed), .stack)
    }

    // MARK: the readers of the earlier chapters

    /// For whom wax is paper: he never finds the way across.
    func testNeedsSeal() throws {
        let solver = Solver()
        func seal(_ map: [String]) -> Bool? { solver.report(Level(id: "t", map: map, reply: true), withDifficulty: false).needsSeal }
        XCTAssertEqual(seal([".-.S.x..", ".x.s..G."]), true)
        XCTAssertEqual(seal(["S..s....", "......G."]), false, "away from the wax you meet as before")
        XCTAssertNil(seal(["S......G"]), "no wax, no question")
    }

    /// For whom you both step in at once: his way costs no more folds, it only saves steps, so counting folds alone would not miss him.
    /// The first board 19-2 had.
    func testNeedsPassCountsSteps() throws {
        let solver = Solver(), both = Solver.Options(bothAtOnce: true)
        let lv = Level(id: "t", map: [".x-s.-.-", "..--G-.x", ".-.--S.."], reply: true)
        let real = try XCTUnwrap(solver.shortest(lv)), his = try XCTUnwrap(solver.shortest(lv, options: both))
        XCTAssertEqual(his.par, real.par); XCTAssertLessThan(his.steps, real.steps)
        XCTAssertFalse(solver.survives(lv, his.path)); XCTAssertTrue(solver.survives(lv, real.path))
        XCTAssertEqual(solver.report(lv, withDifficulty: false).needsPass, true)
    }

    // MARK: words

    func testFacts() throws {
        func facts(_ b: Board, _ c: Cell, _ p: Posture = .open) -> CellFacts { rules.facts(b, c, posture: p, shade: [:], figure: Cell(0, 0)) }
        var b = try board("S..s....", "..s..x..", "......G.")
        XCTAssertEqual(facts(b, Cell(3, 0)).tile, .wax)
        XCTAssertEqual(facts(b, Cell(3, 0)).seal, .willStick(col: 5)); XCTAssertEqual(facts(b, Cell(4, 0)).seal, .willStick(col: 4))
        XCTAssertEqual(facts(b, Cell(2, 1)).note, .crushedHere, "the first press is a press")
        XCTAssertNil(facts(b, Cell(1, 0)).seal)
        rules.stamp(&b)
        XCTAssertEqual(facts(b, Cell(3, 0)).tile, .sealed)
        XCTAssertEqual(facts(b, Cell(3, 0)).seal, .stuck(col: 5, crosses: true)); XCTAssertEqual(facts(b, Cell(4, 0)).seal, .stuck(col: 4, crosses: true))
        for c in [Cell(2, 1), Cell(5, 1)] { XCTAssertNil(facts(b, c).note, "nothing is pressed there again") }
        XCTAssertEqual(facts(b, Cell(2, 1)).seal, .stuck(col: 6, crosses: false))
        XCTAssertEqual(facts(b, Cell(4, 0), .closed).seal, .stuck(col: 5, crosses: true))
        XCTAssertEqual(facts(b, Cell(2, 1), .closed).note, .stackBlocked, "the stone still shuts the stack")
    }

    /// `crosses` is what a figure standing there could do: the same as the engine's own neighbours, on either half.
    func testFactsCrossOnlyWhereOneCanStep() throws {
        func crosses(_ b: Board, _ c: Cell, _ p: Posture, _ sh: [Cell: Int] = [:]) -> Bool? {
            guard case .stuck(_, let x)? = rules.facts(b, c, posture: p, shade: sh, figure: Cell(0, 2)).seal else { return nil }
            return x
        }
        // wax on paper, on a stone, on a gap: rows 0, 1, 2
        var b = try board("..s....G", "..s..x..", "S.s..-..")
        rules.stamp(&b)
        for p in [Posture.open, .standing, .closed] {
            for c in [Cell(2, 0), Cell(5, 0)] { XCTAssertEqual(crosses(b, c, p), true, "paper \(c) \(p)") }
            for c in [Cell(2, 1), Cell(5, 1)] { XCTAssertEqual(crosses(b, c, p), false, "stone \(c) \(p)") }
            for c in [Cell(2, 2), Cell(5, 2)] { XCTAssertEqual(crosses(b, c, p), false, "gap \(c) \(p)") }
            XCTAssertNil(crosses(b, Cell(1, 0), p))
        }
        // leaning, a shadow in the gap: one can stand there and step out onto the wax, not back in over it
        let shade = [Cell(5, 2): 7, Cell(5, 1): 7]
        XCTAssertEqual(crosses(b, Cell(5, 2), .standing, shade), true); XCTAssertEqual(crosses(b, Cell(2, 2), .standing, shade), false)
        XCTAssertEqual(crosses(b, Cell(5, 1), .standing, shade), false, "a shadow on a stone is no ground")
        for c in [Cell(2, 2), Cell(5, 2)] {
            XCTAssertEqual(crosses(b, c, .standing, shade), rules.neighbours(b, c, .standing, shade).contains(Cell(7 - c.c, 2)))
        }
    }

    /// The third page: in its own view it faces the right page, folded down it faces the left one; lying flat it faces nothing.
    func testFactsCrossOnTheThirdPage() throws {
        func crosses(_ b: Board, _ c: Cell, _ p: Posture) -> Bool? {
            guard case .stuck(_, let x)? = rules.facts(b, c, posture: p, shade: [:], figure: Cell(0, 0)).seal else { return nil }
            return x
        }
        for face in [2, 3] {
            // the lifted leaf's squares facing columns 0, 1, 2 of the flat page: paper, a stone, a gap (folded down the leaf is two sheets: in both)
            var b = try Board(level: Level(id: "t", map: ["S...--------", "...........G"], trifold: true), columnsPerPage: 4)
            b.face = face
            b[0, 0] = .wax; b[1, 0] = .wax; b[2, 0] = .wax
            for (q, t) in [Tile.paper, .stone, .empty].enumerated() { b.grid[0][face == 2 ? 11 - q : 8 + q] = t }   // the third page's own
            _ = rules.seal(&b)
            for p in [Posture.open, .standing, .closed] {
                for (q, yes) in [(0, true), (1, false), (2, false)] { for c in [Cell(q, 0), Cell(7 - q, 0)] {
                    XCTAssertEqual(crosses(b, c, p), yes, "face \(face) \(c) \(p)")
                } }
            }
        }
        var flat = try Board(level: Level(id: "t", map: ["S...........", "...........G"], trifold: true), columnsPerPage: 4)
        for t in [Tile.sealed, .sealedOver] { flat[9, 0] = t; XCTAssertNil(crosses(flat, Cell(9, 0), .open)) }
    }
}
