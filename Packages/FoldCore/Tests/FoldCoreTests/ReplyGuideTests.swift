import XCTest
@testable import FoldCore

/// What the app leans on where she answers (vol. 5): the route of the 「?」, the angles it names, and an undo that catches the page mid-turn.
final class ReplyGuideTests: XCTestCase {
    /// The route goes a square at a time (a tap further off would take the shortest way, and she would end up elsewhere), and being on it
    /// means that she is too.
    func testTheRouteKnowsWhereSheIs() throws {
        let c = FoldConfig.standard
        for lv in try LevelPack.bundled().levels where lv.isReply {
            let sol = try XCTUnwrap(lv.solution, lv.id)
            for s in Guide.steps(sol, oneByOne: true) { if case let .walk(cells) = s.kind { XCTAssertEqual(cells.count, 2, lv.id) } }
            for (i, s) in sol.enumerated() {
                let st = Guide.State(s)
                XCTAssertNotNil(st.her, lv.id)
                XCTAssertEqual(Guide.match(sol, from: i, now: st, config: c), i, "\(lv.id) state \(i)")
            }
        }
        let turn17 = try XCTUnwrap(try LevelPack.bundled().levels.first { $0.id == "turn17" }).solution!
        XCTAssertNil(Guide.match(turn17, from: 0, now: .init(cell: Cell(1, 1), angle: 0, face: 0, her: Cell(6, 1)), config: c), "your square, but not hers")
    }

    /// Every lean the route asks for can be left standing by hand. As the app lets a page go (GameModel.restTarget, chapter 3 on): inside a
    /// lock window it settles on its middle, elsewhere between 26° and 89° it stays. From where it settles the route still wins, and
    /// so it does two degrees to either side, wherever the finger let go.
    func testEveryLeanOfTheRouteCanBeHeld() throws {
        let pack = try LevelPack.bundled(), c = pack.config
        var leans = 0
        for lv in pack.levels where lv.isReply {
            let sol = lv.solution!
            func wins(leanAt k: Int, off: Double) throws -> Bool {
                let g = try FoldGame(level: lv, config: c)
                // degree by degree, as a hand does
                func turn(_ to: Double) { while abs(to - g.angle) > 1 { g.setAngle(g.angle + (to > g.angle ? 1 : -1)) }; g.setAngle(to) }
                for i in 1..<sol.count {
                    let was = sol[i - 1], now = sol[i]
                    if was[4] != now[4] {   // ch. 20: the other crease of the trifold; the page in hand is first laid out or folded all the way
                        if g.face != 2 { g.switchCrease() }
                        turn(now[4] == 2 ? Double(now[2]) : now[4] == 3 ? 180 : 0)
                        if now[4] != 2 { g.switchCrease(); turn(Double(now[2])) }
                        if g.face != now[4] { return false }
                        continue
                    }
                    if was[2] == now[2] { if g.step(to: Cell(now[0], now[1])) == [.blocked] { return false }; if g.won { return true }; continue }
                    turn(Double(now[2]) + (i == k ? off : 0))
                    if now[2] > 90, Double(now[2]) < c.foldMin, let w = g.rules.lockWindows(g.board, from: g.char).first(where: { g.angle >= $0.lo - 0.5 && g.angle <= $0.hi + 0.5 }) {
                        turn(w.mid)
                    }
                    g.rest()   // look18: a page left leaning melts the ice, and only then does the shadow on it carry her
                    if g.won { return true }
                    if g.char != Cell(now[0], now[1]) || g.her != Cell(now[5], now[6]) { return false }
                }
                return g.won
            }
            for i in 1..<sol.count where sol[i][2] != sol[i - 1][2] && sol[i][2] > 90 && Double(sol[i][2]) < c.foldMin {
                leans += 1
                XCTAssertTrue(try wins(leanAt: i, off: 0), "\(lv.id): page at \(180 - sol[i][2])°")
                let held = try stride(from: -2.0, through: 2, by: 1).filter { try wins(leanAt: i, off: $0) }
                XCTAssertGreaterThanOrEqual(held.count, 3, "\(lv.id): page at \(180 - sol[i][2])° is too fine for a finger (\(held))")
            }
        }
        XCTAssertEqual(leans, 31, "7 in chapter 17, 9 in chapter 18, 12 in chapter 19, 3 in chapter 20")
    }

    /// A move made while the page was still turning: undo gives the position back and says where the page was going.
    func testUndoSaysWhereThePageWasGoing() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S......G"]))
        g.pushUndo(); g.setAngle(100)
        g.pushUndo(goingTo: 180); g.setAngle(60)
        XCTAssertTrue(g.takeBack()); XCTAssertEqual(g.angle, 100); XCTAssertEqual(g.goingTo, 180)
        XCTAssertTrue(g.undo()); XCTAssertEqual(g.angle, 0); XCTAssertNil(g.goingTo)
        g.setAngle(40); g.restart(goingTo: 90)
        XCTAssertTrue(g.undo()); XCTAssertEqual(g.goingTo, 90)
    }

    /// A close cut short by a button, undone: the page goes on to where it was going, and the whole of it is one fold.
    func testATurnTakenUpAgainIsOneFold() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S......G", ".......x"]))
        func rest(_ a: Double) { g.setAngle(a); g.tally.rest(at: a) }
        g.pushUndo(); g.setAngle(60)
        g.pushUndo(goingTo: 180); rest(0)
        XCTAssertTrue(g.undo()); XCTAssertEqual(g.angle, 60); XCTAssertEqual(g.goingTo, 180)
        rest(180); XCTAssertEqual(g.tally.count, 1)
    }

    /// A close caught half way and pulled open again: where it would have come down on you (3-3 `press` shut at once) or on her, the undo
    /// does not take it up again, it goes back to before the close. Where nobody dies it does.
    func testUndoNeverTakesUpADeadlyClose() throws {
        let press = try XCTUnwrap(try LevelPack.bundled().levels.first { $0.id == "press" })
        for (lv, deadly) in [(press, true), (Level(id: "hers", map: [".S......", "G......x"], reply: true), true), (Level(id: "safe", map: [".S......", "G......."], reply: true), false)] {
            let g = try FoldGame(level: lv)
            g.pushUndo(); g.setAngle(80)
            g.pushUndo(goingTo: 180); g.setAngle(20)
            XCTAssertTrue(g.undo(), lv.id)
            XCTAssertEqual(g.angle, deadly ? 0 : 80, lv.id); XCTAssertEqual(g.goingTo, deadly ? nil : 180, lv.id)
            XCTAssertEqual(g.canUndo, !deadly, lv.id); XCTAssertEqual(g.char, g.board.start, lv.id)
        }
    }
}
