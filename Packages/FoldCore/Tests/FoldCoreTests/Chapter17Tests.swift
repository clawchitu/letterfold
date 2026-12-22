import XCTest
@testable import FoldCore

extension [GameEvent] {
    /// What she died of in these events, if she did.
    var herDeath: Rules.HerCause? { for case let .herFell(why, _) in self { return why }; return nil }
}

/// Vol. 5 ch. 17 「应」 (fold-proto design-ch17.md §1): she answers each step you complete. Small boards, a rule each; the chapter's
/// own levels are in TraceReplayTests.
final class Chapter17Tests: XCTestCase {
    private func game(_ map: String..., lamp: String? = nil, reply: Bool = true) throws -> FoldGame {
        try FoldGame(level: Level(id: "t", map: map, lamp: lamp, reply: reply))
    }

    func testEchoMirrorsOpenAndStacksShut() throws {
        let g = try game(".S.....G", "........", ".....-..")
        XCTAssertEqual(g.her, Cell(7, 0))
        XCTAssertEqual(g.step(to: Cell(2, 0)), [.stepped(to: Cell(2, 0)), .herStepped(to: Cell(6, 0))], "across the crease, mirrored")
        XCTAssertEqual(g.step(to: Cell(2, 1)), [.stepped(to: Cell(2, 1)), .herStepped(to: Cell(6, 1))], "up and down, the same way")
        g.setAngle(180)
        XCTAssertFalse(g.won, "one stack apart, as at the start")
        XCTAssertEqual(g.step(to: Cell(3, 1)), [.stepped(to: Cell(3, 1)), .herStepped(to: Cell(5, 1))], "shut: the same step along the stacks")
        XCTAssertEqual(g.step(to: Cell(3, 2)), [.stepped(to: Cell(3, 2)), .herStepped(to: Cell(2, 2))], "her page has a hole there: she lands on yours, as you would")
    }

    func testSheWaitsAtEdgeCreaseGapStoneDoor() throws {
        let open: [(Rules.Block, String, Int)] = [(.edge, ".......G", -1), (.crease, "....G...", 1), (.gap, "....-G..", 1), (.stone, "....xG..", 1),
                                                  (.door, "....DG..", 1), (.door, "....AG..", 1)]   // A: a gate lying down
        for (why, hers, dc) in open {
            let g = try game(".S......", hers), at = try XCTUnwrap(g.her)
            XCTAssertEqual(g.step(to: Cell(1 + dc, 0)), [.stepped(to: Cell(1 + dc, 0)), .herWaited(facing: Cell(at.c - dc, 1), why: why)], hers)
            XCTAssertEqual(g.her, at, hers)
        }
        // shut: no stack beyond the edge, none under a stone
        let edge = try game(".S......", ".......G"); edge.setAngle(180)
        XCTAssertEqual(edge.step(to: Cell(0, 0)).last, .herWaited(facing: Cell(8, 1), why: .edge), "off the page she stands on")
        let stone = try game(".S......", "..x...G."); stone.setAngle(180)
        XCTAssertEqual(stone.step(to: Cell(2, 0)).last, .herWaited(facing: Cell(5, 1), why: .card), "the back of the stone on the other page")
    }

    /// Only a step that happened is answered: you cannot drive her by walking into a wall.
    func testBumpDoesNotMoveHer() throws {
        let g = try game("xS....G.")
        XCTAssertEqual(g.step(to: Cell(0, 0)), [.blocked])
        XCTAssertEqual(g.her, Cell(6, 0))
    }

    /// A shadow is ground for her too: it carries her as the page leans, and lets her fall when it goes.
    func testTheShadowCarriesHer() throws {
        let g = try game(".S......", "-G--...x")
        g.setAngle(120)
        XCTAssertEqual(g.step(to: Cell(0, 0)).last, .herStepped(to: Cell(2, 1)))
        g.pushUndo()
        XCTAssertTrue(g.setAngle(130).contains(.herSlid(to: Cell(1, 1))))
        XCTAssertEqual(g.char, Cell(0, 0), "you stand on paper: it carries her alone")
        XCTAssertTrue(g.undo())
        XCTAssertEqual(g.her, Cell(2, 1))
        XCTAssertEqual(g.setAngle(0).filter { if case .herSlid = $0 { return true }; if case .herFell = $0 { return true }; return false }, [.herSlid(to: Cell(3, 1)), .herFell(.fell, at: Cell(3, 1))])
        XCTAssertEqual([g.char, g.her], [Cell(1, 0), Cell(1, 1)])
    }

    func testTheCraneCarriesHer() throws {
        let g = try game("S.......", ".....hG.")
        g.step(to: Cell(1, 0))
        XCTAssertEqual(g.setAngle(180).filter { if case .herCarried = $0 { return true }; return false }, [.herCarried(to: Cell(2, 1))])
        XCTAssertEqual(g.her, Cell(2, 1))
    }

    func testEitherDeathStartsTheLevelAgain() throws {
        let you = try game(".S.....x", "......G.")
        you.step(to: Cell(0, 0))
        XCTAssertEqual(you.her, Cell(7, 1))
        let mine = you.setAngle(180)
        XCTAssertTrue(mine.contains(.fell(crushed: true)))
        XCTAssertFalse(mine.contains { if case .herFell = $0 { return true }; return false }, "one death, one event")
        XCTAssertEqual([you.char, you.her], [Cell(1, 0), Cell(6, 1)])

        let hers: [(Rules.HerCause, String, Double)] = [(.stone, ".G.....x", 180), (.glue, "..x..gG.", 180), (.melt, "....~G..", 130)]
        for (cause, row, angle) in hers {
            let g = try game("S.......", row, lamp: cause == .melt ? "L" : nil), home = g.her
            g.step(to: Cell(1, 0))
            XCTAssertNotEqual(g.her, home)
            g.pushUndo()
            let before = (g.char, g.her), events = g.setAngle(angle) + g.rest()
            XCTAssertTrue(events.herDeath == cause, "\(cause): \(events)")
            XCTAssertFalse(events.contains { if case .fell = $0 { return true }; return false }, "\(cause): you did not fall")
            XCTAssertEqual([g.char, g.her], [Cell(0, 0), home], "\(cause)")
            XCTAssertEqual(events.firstIndex(of: .laidFlat), events.firstIndex(of: .herFell(cause, at: try XCTUnwrap(before.1))).map { $0 + 1 }, "\(cause): the move ends there")
            XCTAssertEqual(events.last, .laidFlat, "\(cause)")
            XCTAssertEqual(g.angle, 0, "\(cause): the book lies flat"); XCTAssertEqual(g.posture, .open)
            XCTAssertEqual(g.board.grid, try Board(level: g.level).grid, "\(cause): the board as it began")
            XCTAssertFalse(g.closedOnce)
            XCTAssertEqual(g.trail, [Cell(0, 0)])
            XCTAssertTrue(g.undo())
            XCTAssertEqual([g.char, g.her], [before.0, before.1])
        }
    }

    /// What earlier presses did is gone too, whoever dies; the undo brings it back. The same board without her keeps its print.
    func testADeathTakesThePrintsBack() throws {
        let map = [".S.i-..x", "......G."]
        for reply in [true, false] {
            let g = try FoldGame(level: Level(id: "t", map: map, reply: reply)), fresh = g.board.grid
            g.setAngle(180); g.setAngle(0)
            let printed = g.board.grid
            XCTAssertNotEqual(printed, fresh)
            g.step(to: Cell(0, 0)); g.pushUndo()
            let ev = g.setAngle(180)
            XCTAssertTrue(ev.contains(.fell(crushed: true)))
            XCTAssertEqual(ev.contains(.laidFlat), reply)
            XCTAssertEqual(g.board.grid, reply ? fresh : printed); XCTAssertEqual(g.angle, reply ? 0 : 180); XCTAssertEqual(g.closedOnce, !reply)
            g.undo(); XCTAssertEqual(g.board.grid, printed); XCTAssertEqual(g.char, Cell(0, 0))
        }
    }

    /// Under two stones at once: one beat, one death, and it is yours.
    func testBothUnderStonesIsOneFall() throws {
        let g = try game(".S.....x", ".G...x..")
        g.step(to: Cell(0, 0)); XCTAssertEqual(g.her, Cell(2, 1), "each under a stone")
        let ev = g.setAngle(180)
        XCTAssertEqual(ev.filter { if case .fell = $0 { return true }; if case .herFell = $0 { return true }; return false }, [.fell(crushed: true)])
        XCTAssertEqual([g.char, g.her], [Cell(1, 0), Cell(1, 1)])
    }

    /// The shadow brings her onto your square: met, and nothing moves you any more.
    func testTheShadowBringsHerToYou() throws {
        let g = try game(".SG.....", "-.--...x")
        g.setAngle(120); g.step(to: Cell(1, 1))
        XCTAssertEqual(g.her, Cell(2, 1))
        let ev = g.setAngle(130)
        XCTAssertTrue(ev.contains(.herSlid(to: Cell(1, 1)))); XCTAssertTrue(ev.contains(.won))
        XCTAssertEqual(g.setAngle(0) + g.rest(), []); XCTAssertEqual(g.her, Cell(1, 1))
    }

    /// You slide onto her square, and in the same beat the shadow goes from under her: she falls, nobody has met.
    func testWinIsAskedAfterBothAreCarried() throws {
        let g = try game("--SG.x..", "----x.x.", "-..----x", lamp: "LR")
        g.setAngle(130); g.step(to: Cell(2, 1))
        XCTAssertEqual(g.her, Cell(3, 1))
        let ev = g.setAngle(95)
        XCTAssertTrue(ev.contains(.slid(to: Cell(3, 1)))); XCTAssertTrue(ev.herDeath == .fell)
        XCTAssertFalse(g.won); XCTAssertEqual([g.char, g.her], [Cell(2, 0), Cell(3, 0)])
    }

    /// She stands on water, held by a shadow: a page that stops there owes a rest, though no more ice would melt.
    func testARestIsOwedWhereSheStandsOnWater() throws {
        let g = try game(".S......", "x....G~.", lamp: "L")
        g.setAngle(120); g.rest(); g.setAngle(130); g.rest()
        g.step(to: Cell(0, 0)); XCTAssertEqual(g.her, Cell(6, 1))
        g.setAngle(140)
        XCTAssertEqual(g.restDue(), .afterPause)
        XCTAssertTrue(g.rest().herDeath == .melt)
    }

    func testUndoRestoresHer() throws {
        let g = try game("........", ".S....G.", "........")
        g.pushUndo(); g.step(to: Cell(2, 1))
        g.pushUndo(); g.step(to: Cell(2, 0))
        XCTAssertEqual(g.her, Cell(5, 0))
        XCTAssertTrue(g.undo()); XCTAssertEqual([g.char, g.her], [Cell(2, 1), Cell(5, 1)])
        g.restart(); XCTAssertEqual([g.char, g.her], [Cell(1, 1), Cell(6, 1)])
        XCTAssertTrue(g.undo()); XCTAssertEqual([g.char, g.her], [Cell(2, 1), Cell(5, 1)], "a restart can be undone, with her")
        XCTAssertTrue(g.undo()); XCTAssertEqual([g.char, g.her], [Cell(1, 1), Cell(6, 1)])
        // a drag that comes back to its angle but moved her is worth an undo
        let h = try game("S.......", "..-G...x")
        h.setAngle(120); h.step(to: Cell(1, 0)); h.pushUndo()
        XCTAssertFalse(h.changedSinceUndo)
        h.setAngle(130); h.setAngle(120)
        XCTAssertEqual(h.angle, 120); XCTAssertTrue(h.changedSinceUndo)
    }

    /// Undo is not a step: the shadow that carried her still does. Both stones of 17-2's last row shade (2, 3)
    /// around 120°.
    func testUndoKeepsWhoseShadowCarriesHer() throws {
        let g = try game(".--.S..-", "---.--.-", ".x.---.-", "G.-.-.xx")
        g.setAngle(120)
        for c in [5, 6, 5, 4] { g.step(to: Cell(c, 0)) }
        XCTAssertEqual(g.her, Cell(2, 3))
        g.setAngle(125)
        let riding = g.herRideSrc
        XCTAssertNotNil(riding)
        g.pushUndo(); g.setAngle(120); g.setAngle(0)
        XCTAssertTrue(g.undo())
        XCTAssertEqual(g.herRideSrc, riding)
    }

    /// An undo does not stop where the rest it owes would drown her, any more than where it would drown you.
    func testUndoDoesNotDrownHer() throws {
        let g = try game("S.......", "....~G..", lamp: "L")
        g.step(to: Cell(1, 0)); XCTAssertEqual(g.her, Cell(4, 1))
        g.pushUndo(); g.setAngle(105)
        g.pushUndo(); g.setAngle(120)
        XCTAssertTrue(g.undo())
        XCTAssertEqual(g.angle, 0); XCTAssertEqual(g.her, Cell(4, 1))
        g.setAngle(105)
        XCTAssertTrue(g.rest().herDeath == .melt)
    }

    /// Meeting her: one stack in the shut book, or one square; `G` is only where she started.
    func testMeetingHer() throws {
        // 17-1: away from her, she waits at the edge, and the shut book has you in one stack
        let g = try game("........", ".S.....G", "........")
        XCTAssertEqual(g.step(to: Cell(0, 1)).last, .herWaited(facing: Cell(8, 1), why: .edge))
        XCTAssertEqual(g.setAngle(180).last, .won)

        let r = g.rules
        var b = try Board(level: Level(id: "t", map: ["S.....G.", "........"], reply: true))
        b.her = Cell(6, 1)
        XCTAssertFalse(r.isWin(b, Cell(6, 0), .open), "her first square, and she has left it")
        XCTAssertFalse(r.isWin(b, Cell(1, 0), .closed))
        XCTAssertFalse(r.isWin(b, Cell(1, 1), .open), "one stack, but the book is open")
        XCTAssertTrue(r.isWin(b, Cell(1, 1), .closed))
        XCTAssertTrue(r.isWin(b, Cell(6, 1), .open))
        XCTAssertNil(g.goal, "nothing to walk to: she moves as you do")
        XCTAssertFalse(g.goalInReach)
    }

    /// Until C1 the dead-end check does not know where she is, so it is not asked on her levels.
    func testNoDeadEndIsReported() throws {
        let map = ["S-....--", "-......-", ".g....G."]
        for reply in [false, true] {
            let g = try FoldGame(level: Level(id: "t", map: map, reply: reply))
            XCTAssertEqual(g.setAngle(180).contains(.deadEnd), !reply)
            XCTAssertEqual(g.stuck, !reply)
        }
    }
}
