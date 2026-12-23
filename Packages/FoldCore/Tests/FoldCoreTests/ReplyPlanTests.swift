import XCTest
@testable import FoldCore

/// The UI tests' plan for the levels where she answers (App/UITests/ReplyPlan.swift), from levels.json's solutions, so that a level can be
/// swapped without anyone picking squares by hand. A walk there is one tap a step, since where she waits depends on the way; every act says
/// where it leaves her; every lean is an angle the app's page can rest at, with the tolerance that still wins.
/// LF_WRITE_PLAN=1 swift test --filter ReplyPlanTests rewrites the file; otherwise the test fails if it is stale.
final class ReplyPlanTests: XCTestCase {
    /// The chapters it covers; 17's are written out in Chapter17UITests.
    static let chapters = 18...20

    enum Act: CustomStringConvertible {
        case step(Cell, her: Cell), lean(phys: Int, tol: Int, her: Cell), shut(her: Cell), open(her: Cell), foldThird(her: Cell), unfoldThird(her: Cell), last(Cell), lastShut
        var description: String {
            func at(_ h: Cell) -> String { "her: (\(h.c), \(h.r))" }
            return switch self {
            case let .step(c, h): ".step(\(c.c), \(c.r), \(at(h)))"
            case let .lean(p, t, h): ".lean(\(p), tol: \(t), \(at(h)))"
            case let .shut(h): ".shut(\(at(h)))"
            case let .open(h): ".open(\(at(h)))"
            case let .foldThird(h): ".foldThird(\(at(h)))"
            case let .unfoldThird(h): ".unfoldThird(\(at(h)))"
            case let .last(c): ".last(\(c.c), \(c.r))"
            case .lastShut: ".lastShut"
            }
        }
    }
    struct State { let you: Cell, her: Cell, angle: Double, face: Int }

    /// A drag to `a`, a degree at a time; the page then settles where the app lets it (GameModel.restTarget) and rests. False if anyone died.
    private func turn(_ g: FoldGame, _ a: Double, settles: Bool) -> Bool {
        var ev: [GameEvent] = []
        func go(_ to: Double) { while !g.won, abs(g.angle - to) > 0.01, !ev.contains(.laidFlat) { ev += g.setAngle(abs(to - g.angle) <= 1 ? to : g.angle + (to > g.angle ? 1 : -1)) } }
        go(a)
        if settles && !g.won {
            let lock = g.rules.lockWindows(g.board, from: g.char).first { a >= $0.lo - 0.5 && a <= $0.hi + 0.5 }
            go(lock?.mid ?? (a > 90 && a < g.config.foldMin ? a : a >= g.config.foldMin ? 180 : a < 45 ? 0 : 90))
        }
        ev += g.rest()
        return !ev.contains(.laidFlat)
    }
    private func step(_ g: FoldGame, _ s: State) -> Bool {
        let shut = g.posture == .closed
        guard let n = g.neighbours.first(where: { shut ? g.rules.proj($0.c) == g.rules.proj(s.you.c) && $0.r == s.you.r : $0 == s.you }) else { return false }
        return !g.step(to: n).contains(.blocked)
    }
    /// Chapter 20: the third page folded onto the right one (face 3) or laid flat again (0), the book flat before and after.
    private func third(_ g: FoldGame, _ face: Int) -> Bool {
        g.creaseBlock == nil && !g.switchCrease().contains(.blocked) && turn(g, face == 3 ? 180 : 0, settles: false) && !g.switchCrease().contains(.blocked) && g.face == face
    }
    /// The solution played with the page let go at `angles[k]` instead of the solver's angle at state k. nil if it does not go as the solver says.
    private func play(_ lv: Level, _ states: [State], _ angles: [Int: Double], settled: Set<Int>) -> FoldGame? {
        guard let g = try? FoldGame(level: lv) else { return nil }
        for k in 1..<states.count {
            let s = states[k], turned = s.angle != states[k - 1].angle, creased = s.face != states[k - 1].face
            guard creased ? !turned && third(g, s.face) : turned ? turn(g, angles[k] ?? s.angle, settles: settled.contains(k)) : step(g, s) else { return nil }
            guard g.char == s.you, g.her == s.her else { return nil }
            if g.won { return k == states.count - 1 ? g : nil }
        }
        return nil
    }

    func plan(_ lv: Level) throws -> [Act] {
        let states = try XCTUnwrap(lv.solution, lv.id).map { State(you: Cell($0[0], $0[1]), her: Cell($0[5], $0[6]), angle: Double($0[2]), face: $0[4]) }
        let leans = states.indices.dropFirst().filter { states[$0].angle != states[$0 - 1].angle && states[$0].angle > 0 && states[$0].angle < 180 }
        let settled = Set(leans)
        XCTAssertNotNil(play(lv, states, [:], settled: []), "\(lv.id): the solution")
        var angles: [Int: Double] = [:], tol: [Int: Int] = [:]
        for k in leans {
            // the middle of the widest run of angles from which the rest of the solution still goes as written
            // (as the page reads them: 34° may be anything from 33.5° to 34.5°)
            let good = Set((26...154).filter { p in
                [0, -0.49, 0.49].allSatisfy { off in play(lv, states, angles.merging([k: Double(180 - p) + off]) { $1 }, settled: settled.filter { $0 <= k }) != nil }
            })
            var best = (p: -1, t: -1)
            for p in good.sorted(by: { abs(Double(180 - $0) - states[k].angle) < abs(Double(180 - $1) - states[k].angle) }) {
                var t = 0
                while t < 8, good.contains(p - t - 1), good.contains(p + t + 1) { t += 1 }
                if t > best.t { best = (p, t) }
            }
            guard best.p > 0 else { XCTFail("\(lv.id): no angle can be let go at for state \(k)"); return [] }
            angles[k] = Double(180 - best.p); tol[k] = best.t
        }
        // each lean off by its tolerance, the others where they are aimed
        for k in leans {
            while tol[k]! > 0, [-1, 1].contains(where: { play(lv, states, angles.merging([k: angles[k]! + Double($0) * (Double(tol[k]!) + 0.49)]) { $1 }, settled: settled) == nil }) { tol[k]! -= 1 }
            XCTAssertGreaterThan(tol[k]!, 0, "\(lv.id): state \(k) needs its angle to the degree")
        }
        XCTAssertNotNil(play(lv, states, angles, settled: settled), "\(lv.id): the plan")
        return states.indices.dropFirst().map { k in
            let s = states[k], end = k == states.count - 1, tapped = states[k - 1].angle >= 180 ? Cell(Rules().proj(s.you.c), s.you.r) : s.you
            if s.face != states[k - 1].face {
                XCTAssertFalse(end, "\(lv.id) ends on the third page: the UI tests have no act for that")
                return s.face == 3 ? .foldThird(her: s.her) : .unfoldThird(her: s.her)
            }
            if s.angle == states[k - 1].angle { return end ? .last(tapped) : .step(tapped, her: s.her) }
            if s.angle >= 180 { return end ? .lastShut : .shut(her: s.her) }
            if s.angle == 0 { return .open(her: s.her) }
            XCTAssertFalse(end, "\(lv.id) ends on a lean: the UI tests have no act for that yet")
            return .lean(phys: 180 - Int(angles[k]!), tol: tol[k]!, her: s.her)
        }
    }

    func testPlanIsCurrent() throws {
        let levels = try LevelPack.bundled().levels
        var out = """
        // Generated by Packages/FoldCore/Tests/FoldCoreTests/ReplyPlanTests.swift from levels.json `solution`. Do not edit:
        // LF_WRITE_PLAN=1 swift test --filter ReplyPlanTests
        // Angles are physical (180 flat, 0 shut). `n`: the level's place in the book (-startLevel). `folds`, `steps`: what the solution takes.
        extension ReplyUITests {
            struct Plan { let id: String, chapter: Int, n: Int, folds: Int, steps: Int, acts: [Act] }
            static let plans: [Plan] = [

        """
        for (i, lv) in levels.enumerated() where Self.chapters.contains(lv.chapter ?? 0) && lv.isReply {
            let sol = try XCTUnwrap(lv.solution), folds = zip(sol, sol.dropFirst()).filter { $0[2] != $1[2] || $0[4] != $1[4] }.count
            XCTAssertEqual(folds, lv.expect?.changes, "\(lv.id): the solution is at par")
            out += "        Plan(id: \"\(lv.id)\", chapter: \(lv.chapter!), n: \(i + 1), folds: \(folds), steps: \(sol.count - 1 - folds), acts: [\n            "
            out += try plan(lv).map(\.description).joined(separator: ", ") + "]),\n"
        }
        out += "    ]\n}\n"
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../App/UITests/ReplyPlan.swift").standardized
        if ProcessInfo.processInfo.environment["LF_WRITE_PLAN"] == "1" { try out.write(to: url, atomically: true, encoding: .utf8) }
        XCTAssertEqual(try? String(contentsOf: url, encoding: .utf8), out, "App/UITests/ReplyPlan.swift is stale: LF_WRITE_PLAN=1 swift test --filter ReplyPlanTests")
    }
}
