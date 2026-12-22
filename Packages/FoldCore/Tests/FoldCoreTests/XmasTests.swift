import XCTest
@testable import FoldCore

/// The Christmas card's four levels (docs/xmas-1.1.1.md): the web card's boards and rules, and nothing of the book's touched.
/// After a sync, LF_WRITE_PLAN=1 rewrites the UI test's plan (tools/sync-xmas.sh does it).
final class XmasTests: XCTestCase {
    private var pack: LevelPack!
    override func setUpWithError() throws { pack = try LevelPack.xmas() }

    private func game(_ i: Int) throws -> FoldGame {
        let g = try FoldGame(level: pack.levels[i], config: pack.config)
        g.cardRules = true
        return g
    }
    private func text(_ b: Board) -> [String] { b.grid.map { String($0.map { $0 == .start ? "." : $0.rawValue }) } }
    private func crushed(_ e: [GameEvent]) -> Bool { e.contains(.fell(crushed: true)) }
    private func presses(_ e: [GameEvent]) -> Bool { e.contains { if case .stamped = $0 { true } else { false } } }

    func testFourLevelsOfVolumeTwoTiles() throws {
        XCTAssertEqual(pack.levels.map(\.id), ["xmas.1", "xmas.2", "xmas.3", "xmas.4"])
        XCTAssertEqual(pack.config, try LevelPack.bundled().config)
        for lv in pack.levels { XCTAssertTrue(Set(lv.map.joined()).isSubset(of: Set("-.SGxI")), "\(lv.id): \(lv.map)") }
        XCTAssertEqual(pack.levels[3].tree, [1, 2, 3, 3, 4, 4])
        XCTAssertEqual(pack.levels.map { $0.mark == true }, [false, false, true, false])
    }

    /// Solvable by the book's own solver too, from every board a few closes can make.
    func testSolvable() throws {
        let solver = Solver(pack.config)
        for (i, lv) in pack.levels.enumerated() {
            XCTAssertTrue(solver.canStillWin(lv, board: try game(i).board, from: try game(i).char, angle: 0), lv.id)
        }
    }

    func testTheBookStillHas96() throws {
        let book = try LevelPack.bundled()
        XCTAssertEqual(book.levels.count, 96)
        XCTAssertTrue(book.levels.allSatisfy { !$0.id.hasPrefix("xmas") && $0.mark == nil && $0.tree == nil })
        XCTAssertEqual(Set(book.levels.map(\.id)).count, 96)
    }

    // MARK: the shortest solutions, move by move, against what the web card's engine says

    private struct Replay: Decodable {
        struct Step: Decodable { var at: String, angle: Double, grid: [String], reach: String, won: Bool }
        var id: String, steps: [Step]
    }

    func testShortestSolutionsStepByStep() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "xmas-replay", withExtension: "json", subdirectory: "Fixtures"))
        let all = try JSONDecoder().decode([Replay].self, from: Data(contentsOf: url))
        XCTAssertEqual(all.map(\.id), pack.levels.map(\.id))
        for (i, r) in all.enumerated() {
            let g = try game(i), lv = pack.levels[i]
            XCTAssertEqual(r.steps.count, lv.solution?.count)
            XCTAssertEqual(r.steps.count - 1, lv.len)
            for (k, s) in r.steps.enumerated() {
                let at = "\(lv.id) step \(k)"
                if k > 0 {
                    if s.angle != g.angle { g.setAngle(s.angle) }
                    else {
                        let p = s.at.split(separator: ",").map { Int($0)! }
                        XCTAssertFalse(g.step(to: Cell(p[0], p[1])).contains(.blocked), at)
                    }
                }
                XCTAssertEqual(g.char.description, s.at, at)
                XCTAssertEqual(text(g.board), s.grid.map { $0.replacingOccurrences(of: "S", with: ".") }, at)
                XCTAssertEqual(g.won, s.won, at)
                if !g.won {
                    let cells = (0..<g.board.h).flatMap { y in (0..<g.board.w).map { Cell($0, y) } }
                    XCTAssertEqual(cells.filter { g.path(to: $0) != nil }.map(\.description).joined(separator: " "), s.reach, at)
                }
            }
            XCTAssertTrue(g.won, lv.id)
        }
    }

    // MARK: the three rules where the card is not the book

    /// ① A stone over the figure presses nothing: no snow spreads or prints, the figure is back at the start.
    func testCrushPressesNothing() throws {
        let g = try game(2)
        let before = g.board
        let e = g.setAngle(180)
        XCTAssertTrue(crushed(e)); XCTAssertFalse(presses(e))
        XCTAssertEqual(g.board, before); XCTAssertEqual(g.char, g.board.start); XCTAssertEqual(g.trail, [g.board.start])
        XCTAssertFalse(g.won)
        g.setAngle(0)
        XCTAssertEqual(g.board, before)
        // one square to the right it is safe, and the same close snows
        g.step(to: Cell(1, 1))
        let ok = g.setAngle(180)
        XCTAssertFalse(crushed(ok)); XCTAssertTrue(presses(ok)); XCTAssertNotEqual(g.board, before)
    }

    /// ② One close is one ring, however the hand trembles: only opening to 90° arms the next.
    func testOneClosePressesOnce() throws {
        let g = try game(3)
        XCTAssertTrue(presses(g.setAngle(155)))
        let once = g.board
        for a in [150.0, 180, 120, 160, 91, 180, 154, 155] { XCTAssertFalse(presses(g.setAngle(a)), "\(a)") }
        XCTAssertEqual(g.board, once)
        g.setAngle(90)
        XCTAssertTrue(presses(g.setAngle(155)))
        XCTAssertNotEqual(g.board, once)
        // an undone close can be made again
        let h = try game(3)
        h.pushUndo(); h.setAngle(180); h.undo()
        XCTAssertTrue(presses(h.setAngle(180))); XCTAssertEqual(h.board, once)
    }

    /// ③ Won shut on her stack, or open on her very square — never open on the square facing her.
    func testWinning() throws {
        // shut: her square is on the right page, the figure comes up on the left one
        let g = try game(3)
        for s in pack.levels[3].solution!.dropFirst() { if Double(s[2]) != g.angle { g.setAngle(Double(s[2])) } else { g.step(to: Cell(s[0], s[1])) } }
        XCTAssertTrue(g.won); XCTAssertEqual(g.char, Cell(3, 0)); XCTAssertEqual(g.goal, Cell(4, 0)); XCTAssertEqual(g.posture, .closed)
        // open: across while shut, open the card, then walk up to her
        let h = try game(0)
        for c in [Cell(1, 2), Cell(2, 2)] { h.step(to: c) }
        h.setAngle(180); h.step(to: Cell(5, 1)); h.setAngle(0)
        XCTAssertFalse(h.won)
        XCTAssertTrue(h.step(to: Cell(5, 0)).contains(.won))
        // won, nothing presses any more: the card opens and shuts on the same snow
        let snow = g.board
        g.setAngle(0); g.setAngle(180)
        XCTAssertEqual(g.board, snow); XCTAssertEqual(g.char, Cell(3, 0))
    }

    /// The thread is wound in when the figure walks back over it (the card only).
    func testWalkingBackWindsTheThreadIn() throws {
        let g = try game(3)
        g.step(to: Cell(5, 6)); g.step(to: Cell(6, 6)); g.step(to: Cell(5, 6))
        XCTAssertEqual(g.trail, [Cell(4, 6), Cell(5, 6)])
        let b = try FoldGame(level: pack.levels[3], config: pack.config)
        b.step(to: Cell(5, 6)); b.step(to: Cell(4, 6))
        XCTAssertEqual(b.trail.count, 3)
    }

    /// Without the card's flag the engine plays on as before: volumes 1–4 never set it.
    func testTheBooksRulesAreAsTheyWere() throws {
        let g = try FoldGame(level: pack.levels[2], config: pack.config)
        XCTAssertFalse(g.cardRules)
        let e = g.setAngle(180)
        XCTAssertTrue(crushed(e)); XCTAssertTrue(presses(e))   // the book presses even as the stone comes down
    }

    // MARK: the way up the tree, and the hint

    private struct Seeded: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }

    /// Tapping her on the last level: a real way there, near the shortest, the same for the same seed, different between seeds.
    func testWanderingUpTheTree() throws {
        let g = try game(3)
        for c in [Cell(5, 6), Cell(6, 6), Cell(7, 6)] { g.step(to: c) }
        g.setAngle(180); g.step(to: Cell(7, 5)); g.setAngle(0); g.setAngle(180)
        let goal = try XCTUnwrap(g.goal), short = try XCTUnwrap(g.path(to: goal))
        var ways: Set<[Cell]> = []
        for seed in 1...20 as ClosedRange<UInt64> {
            var a = Seeded(s: seed), b = Seeded(s: seed)
            let w = try XCTUnwrap(g.wander(to: goal, using: &a))
            XCTAssertEqual(w, g.wander(to: goal, using: &b))
            XCTAssertLessThanOrEqual(w.count, short.count + 6)
            XCTAssertEqual(Set(w.map { Cell(g.rules.proj($0.c), $0.r) }).count, w.count, "no square twice")
            ways.insert(w)
        }
        XCTAssertEqual(ways.count, 4)   // as many as the web card finds from here
        var r = Seeded(s: 7)
        for c in try XCTUnwrap(g.wander(to: goal, using: &r)) { XCTAssertFalse(g.step(to: c).contains(.blocked)) }
        XCTAssertTrue(g.won)
        // a close goal is simply walked to, and no way is no way
        let h = try game(1)
        XCTAssertNil(h.wander(to: Cell(4, 0), using: &r))
        XCTAssertEqual(h.wander(to: Cell(2, 1), using: &r), [Cell(1, 1), Cell(2, 1)])
    }

    /// The hint leads home one act at a time, from the start of every level, and costs what the shortest solution does.
    func testTheHintAlwaysLeadsHome() throws {
        for (i, lv) in pack.levels.enumerated() {
            let g = try game(i)
            var acts = 0
            while !g.won {
                let s = try XCTUnwrap(g.cardSolution(), lv.id)
                acts += 1
                guard acts < 40, s.count > 1 else { XCTFail(lv.id); break }
                if Double(s[1][2]) != g.angle { XCTAssertFalse(crushed(g.setAngle(Double(s[1][2]))), lv.id) }
                else { XCTAssertFalse(g.step(to: Cell(s[1][0], s[1][1])).contains(.blocked), lv.id) }
            }
            XCTAssertEqual(acts, lv.len, lv.id)
        }
    }

    // MARK: the UI test's plan

    func testUIPlanIsCurrent() throws {
        var out = """
        // Generated by FoldCoreTests/XmasTests from FoldCore's xmas.json (the shortest solutions). Do not edit: tools/sync-xmas.sh
        // Shut walks tap one stack at a time (tile ids use the left page's column).

        let xmasPlan: [(id: String, acts: [PlanAct])] = [

        """
        for lv in pack.levels {
            let s = try XCTUnwrap(lv.solution)
            var acts: [String] = []
            for (a, b) in zip(s, s.dropFirst()) {
                if a[2] != b[2] { acts.append(b[2] >= 155 ? ".close" : ".open") }
                else { acts.append(".walk(\(b[2] >= 155 ? min(b[0], 7 - b[0]) : b[0]), \(b[1]), 1)") }
            }
            out += "    (\"\(lv.id)\", [\(acts.joined(separator: ", "))]),\n"
        }
        out += "]\n"
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/UITests/XmasPlan.swift").standardizedFileURL
        if ProcessInfo.processInfo.environment["LF_WRITE_PLAN"] == "1" { try out.write(to: url, atomically: true, encoding: .utf8) }
        XCTAssertEqual(try? String(contentsOf: url, encoding: .utf8), out, "App/UITests/XmasPlan.swift is stale: tools/sync-xmas.sh")
    }
}
