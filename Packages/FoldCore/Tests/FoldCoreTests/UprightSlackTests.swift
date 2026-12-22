import XCTest
@testable import FoldCore

/// Issue #19: a finger trembling at 90° rolls the loose stones once; a page really turned back rolls them again. Played on every level
/// with loose stones, through the game itself; the control runs without the slack show the levels would otherwise roll on.
final class UprightSlackTests: XCTestCase {
    /// A drag through `path` (fold degrees), 1° at a time between its points. Returns how often stones rolled, and the end board.
    private func drag(_ level: Level, _ path: [Double], slack on: Bool = true) throws -> (rolls: Int, stones: Int, board: Board) {
        let g = try FoldGame(level: level)
        _ = g.setAngle(path[0])
        var s = UprightSlack(from: g.angle), rolls = 0, stones = 0, at = path[0]
        for to in path.dropFirst() {
            while at != to {
                at = abs(to - at) <= 1 ? to : at + (to > at ? 1 : -1)
                let a = on ? s.rules(at) : at
                XCTAssertLessThanOrEqual(abs(a - at), UprightSlack.width, "drawn at the finger, never further from the rules than the slack")
                for e in g.setAngle(a) { if case let .rolled(r) = e { rolls += 1; stones += r.count } }
            }
        }
        return (rolls, stones, g.board)
    }
    private func levels() throws -> [Level] {
        try LevelPack.bundled().levels.filter { try Board(level: $0).grid.contains { $0.contains(.loose) } }
    }

    func testTremblingRollsOnce() throws {
        var trembling: [Double] = [0, 89.9]
        for _ in 0..<6 { trembling += [90.1, 89.9] }
        trembling.append(90.1)
        var control = 0, seen = 0
        for l in try levels() {
            let once = try drag(l, [0, 89.9, 90.1]), many = try drag(l, trembling), bare = try drag(l, trembling, slack: false)
            XCTAssertEqual(many.stones, once.stones, l.id); XCTAssertEqual(many.board, once.board, l.id)
            seen += 1; if bare.stones > once.stones { control += 1 }
        }
        XCTAssertGreaterThan(seen, 20); XCTAssertGreaterThan(control, 10, "without it the stones do roll on")
    }

    func testARealTurnBackStillRolls() throws {
        for l in try levels() {
            for back: Double in [88.4, 70, 0] {
                let path: [Double] = [0, 95, back, 95], held = try drag(l, path), bare = try drag(l, path, slack: false)
                XCTAssertEqual(held.stones, bare.stones, "\(l.id) back to \(back)"); XCTAssertEqual(held.board, bare.board, l.id)
            }
        }
    }

    func testOnlyNearUprightAndOnlyAfterACrossing() {
        var s = UprightSlack(from: 0)
        XCTAssertEqual(s.rules(89.5), 89.5); XCTAssertEqual(s.rules(90.2), 90.2, "the first crossing counts at once")
        XCTAssertEqual(s.rules(89.9), 90); XCTAssertEqual(s.rules(88.5), 90, "not past the slack")
        XCTAssertEqual(s.rules(88.4), 88.4, "past it"); XCTAssertLessThan(s.rules(91.2), 90); XCTAssertEqual(s.rules(91.6), 91.6)
        // from a standing page the finger's first tremble does not count either
        s = UprightSlack(from: 90)
        XCTAssertEqual(s.rules(89.9), 90); XCTAssertEqual(s.rules(88), 88)
    }
}
