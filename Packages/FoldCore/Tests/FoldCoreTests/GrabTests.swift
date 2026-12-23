import XCTest
@testable import FoldCore

/// A turning page caught by the hand (Opus's second review of #26). The app notes a fold when the page comes to rest (`GameModel.settle`); a page
/// caught on its way and then left there, because the drag was called off, never did: it could be walked from for nothing.
/// `Hand` does what the app does: a save before each move, the rest noted where a turn arrives, none where one is cut short.
final class GrabTests: XCTestCase {
    struct Dice: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s ^ (s >> 33) }
    }
    struct Hand {
        let g: FoldGame
        init(_ lv: Level, _ config: FoldConfig) throws { g = try FoldGame(level: lv, config: config) }
        func died(_ ev: [GameEvent]) -> Bool { ev.contains { switch $0 { case .fell, .herFell, .flipCrushed, .laidFlat: true; default: false } } }
        /// The turn arrives: settle, then what the rest melts or freezes.
        func arrive() -> [GameEvent] { g.tally.rest(at: g.angle); return g.rest() }
        @discardableResult func turn(to a: Double) -> [GameEvent] { g.pushUndo(); return g.setAngle(a) + arrive() }
        /// The page is on its way and is caught at `a`; the drag is called off. It stays there, and the pause may melt the ice.
        @discardableResult func caught(at a: Double) -> [GameEvent] { g.pushUndo(); let ev = g.setAngle(a); if !g.won { g.pushUndo(); g.takeBack() }; return ev + g.rest() }
        /// Caught at `mid`, carried on under the finger and let go at `a`: one fold.
        @discardableResult func carried(by mid: Double, to a: Double) -> [GameEvent] { g.pushUndo(); let ev = g.setAngle(mid); g.pushUndo(); return ev + g.setAngle(a) + arrive() }
        func crease() { g.pushUndo(); g.switchCrease() }
        func flip() { g.pushUndo(); g.flip(); g.tally.turn() }
        func step(_ n: Cell) { g.pushUndo(); g.step(to: n) }
        /// One state of the shortest solution: a step, or the hinge brought to (face, angle) with `hinge`.
        func go(_ s: [Int], hinge: (Double) throws -> Void) rethrows {
            let cell = Cell(s[0], s[1]), a = Double(s[2]), face = s[4]
            if face == g.face && a == g.angle { step(cell); return }
            if !g.board.trifold && face != g.face { flip(); return }
            if face == g.face { try hinge(a); return }
            if g.face != 2 { crease() }
            if face != 2 { let b: Double = face == 3 ? 180 : 0; if b != g.angle { try hinge(b) }; crease() }
            if a != g.angle { try hinge(a) }
        }
    }

    /// 17-2 (its board of today), every turn caught at its angle and the drag called off: as many folds as ever.
    func testCaughtAndCalledOffStillCounts() throws {
        let lv = Level(id: "t", map: [".--.S..-", "---.--.-", ".x.---.-", "G.-.-.xx"], reply: true), best = try XCTUnwrap(Solver().shortest(lv))
        XCTAssertEqual(best.par, 3)
        for deaths in [false, true] {
            let h = try Hand(lv, .standard)
            for s in best.path.dropFirst() {
                if s.angle != h.g.angle {
                    h.caught(at: s.angle); XCTAssertEqual(h.g.angle, s.angle)
                    if deaths, s.angle == 125 { XCTAssertTrue(h.died(h.turn(to: 155))); h.g.undo(); XCTAssertEqual(h.g.angle, 125) }
                } else { h.step(s.cell) }
            }
            h.g.tally.rest(at: h.g.angle)   // the win notes it (GameModel.win)
            XCTAssertTrue(h.g.won); XCTAssertEqual(h.g.tally.count, 3)
        }
    }

    /// The whole book: each solution with every turn caught and left, then with every turn caught, carried on and let go. Par, no less and no more.
    func testEverySolutionCaughtIsPar() throws {
        let pack = try LevelPack.bundled()
        for lv in pack.levels {
            let sol = try XCTUnwrap(lv.solution, lv.id), par = try XCTUnwrap(lv.expect?.changes, lv.id)
            for left in [true, false] {
                let h = try Hand(lv, pack.config)
                for s in sol.dropFirst() { h.go(s) { a in if left { h.caught(at: a) } else { h.carried(by: ((h.g.angle + a) / 2).rounded(), to: a) } } }
                h.g.tally.rest(at: h.g.angle)
                XCTAssertTrue(h.g.won, "\(lv.id) \(left)"); XCTAssertEqual(h.g.tally.count, par, "\(lv.id), left there: \(left)")
            }
        }
    }

    /// Stopping counts once, however often one walks from there, takes the walk back and walks again; an unused stop is no fold.
    func testAStopCountsOnce() throws {
        for (map, trifold) in [(["S......G", "........"], false), (["....S......G", "............"], true)] {
            let h = try Hand(Level(id: "t", map: map, trifold: trifold), .standard), a = h.g.board.start, b = Cell(a.c + 1, 0)
            h.caught(at: 60); XCTAssertEqual(h.g.tally.count, 0)
            for _ in 0..<3 { h.step(b); XCTAssertEqual(h.g.tally.count, 1); h.g.undo(); XCTAssertEqual(h.g.char, a) }
            h.step(b); h.step(a); XCTAssertEqual(h.g.tally.count, 1)
            h.turn(to: 0); XCTAssertEqual(h.g.tally.count, 2)
            h.caught(at: 60); h.turn(to: 120); XCTAssertEqual(h.g.tally.count, 3, "on the same way: one fold, as one turn of the page")
            h.caught(at: 150); h.turn(to: 0); XCTAssertEqual(h.g.tally.count, 5, "and back: it had stopped there")
            h.carried(by: 60, to: 0); XCTAssertEqual(h.g.tally.count, 5, "never let go: as ever, only where it comes to rest")
        }
    }

    /// The third page caught nearly down, and the other crease taken from there: that was a fold.
    func testCaughtThenTheOtherCrease() throws {
        let h = try Hand(Level(id: "t", map: ["S..........G", "............"], trifold: true), .standard)
        h.crease(); h.caught(at: 170); XCTAssertEqual(h.g.tally.count, 0)
        h.crease(); XCTAssertEqual(h.g.face, 3); XCTAssertEqual(h.g.tally.count, 1)
        h.g.undo(); h.crease(); XCTAssertEqual(h.g.tally.count, 1, "once")
    }

    /// A fold noted by its rest is paid for: undone and then walked, it is still one.
    func testAFoldUndoneThenAStepIsStillOne() throws {
        for a in [30.0, 60, 90, 120, 150, 180] {
            let h = try Hand(Level(id: "t", map: ["S......G", "........"]), .standard), b = Cell(1, 0)
            h.turn(to: a); XCTAssertEqual(h.g.tally.count, 1)
            h.g.undo(); XCTAssertEqual(h.g.angle, 0); h.step(b)
            XCTAssertEqual(h.g.char, b); XCTAssertEqual(h.g.tally.count, 1, "to \(a) and undone")
        }
    }

    /// Left on its way, the page turns back, and that throws you off the book (ch. 12, laid flat): it had stopped there, a fold.
    func testTurnedBackFromAStopIntoADeath() throws {
        let h = try Hand(Level(id: "t", map: ["........S.G.", "............"], trifold: true), .standard)
        h.turn(to: 120); h.caught(at: 45); XCTAssertEqual(h.g.tally.count, 1)
        XCTAssertTrue(h.turn(to: 180).contains(.laidFlat)); XCTAssertEqual(h.g.angle, 0)
        XCTAssertEqual(h.g.tally.count, 2)
    }

    // MARK: random

    /// Every solution of the book with catches, calls-off, undone turns and undone deaths thrown in: never under par.
    func testNoWinUnderPar() throws {
        let pack = try LevelPack.bundled()
        var dice = Dice(s: 11), detours = 0, deaths = 0
        for lv in pack.levels { for _ in 0..<6 {
            let h = try Hand(lv, pack.config), g = h.g
            func any() -> Double { Double(Int.random(in: 0...36, using: &dice) * 5) }
            func detour() {
                while Int.random(in: 0..<3, using: &dice) == 0 {
                    let was = (g.board, g.char, g.angle), count = g.tally.count
                    var moves = 0
                    for _ in 0..<Int.random(in: 1...4, using: &dice) where !g.won {
                        let ev: [GameEvent]
                        switch Int.random(in: 0..<4, using: &dice) {
                        case 0: ev = h.turn(to: any())
                        case 1: ev = h.caught(at: any())
                        case 2: ev = h.carried(by: any(), to: any()); moves += 1
                        default: if let n = g.neighbours.randomElement(using: &dice) { h.step(n) } else { h.turn(to: any()) }; ev = []
                        }
                        moves += 1; if h.died(ev) { deaths += 1 }
                    }
                    for _ in 0..<moves { g.takeBack() }
                    detours += 1
                    XCTAssertEqual(g.board, was.0, lv.id); XCTAssertEqual(g.char, was.1, lv.id); XCTAssertEqual(g.angle, was.2, lv.id)
                    XCTAssertGreaterThanOrEqual(g.tally.count, count, lv.id)
                }
            }
            for s in try XCTUnwrap(lv.solution, lv.id).dropFirst() {
                detour()
                h.go(s) { a in
                    detour()
                    switch Int.random(in: 0..<3, using: &dice) {
                    case 0: h.turn(to: a)
                    case 1: h.caught(at: a)
                    default: h.carried(by: ((g.angle + a) / 2).rounded(), to: a)
                    }
                }
            }
            g.tally.rest(at: g.angle)
            XCTAssertTrue(g.won, lv.id); XCTAssertGreaterThanOrEqual(g.tally.count, try XCTUnwrap(lv.expect?.changes), lv.id)
        } }
        print("caught: \(detours) detours, \(deaths) deaths")
    }

    /// Random play beside a book-keeper of its own, who writes down only the folds of the line that still stands: a page left somewhere and
    /// used there (walked from, rested, the other crease taken, turned over), or arrived.
    func testNeverBelowTheFoldsMade() throws {
        let pack = try LevelPack.bundled()
        var calls = 0
        for seed in [UInt64(5), 6, 7, 8] { var dice = Dice(s: seed)
        for lv in pack.levels { for _ in 0..<12 {
            let h = try Hand(lv, pack.config), g = h.g
            struct Line {
                var made = 0, at = 0.0, stop: Double?
                /// Gone from a stop to `a`: a fold of its own if that was back.
                mutating func leave(_ a: Double) { if let s = stop, (a - s) * (s - at) < 0 { made += 1; at = s }; stop = nil }
            }
            var line = Line(), saved: [Line] = [], exact = true
            func use() { line.leave(g.angle); if line.at != g.angle { line.made += 1; line.at = g.angle } }
            func fell(_ ev: [GameEvent]) { if ev.contains(.laidFlat) { line.at = 0; if lv.isReply { line.made = 0 } } }
            func hinge(_ a: Double) { let ev = g.setAngle(a); if ev.contains(.laidFlat) { line.leave(a) }; fell(ev) }
            /// Saved at an angle it only passes: given back, it is a stop.
            func save() { var l = line; l.leave(g.angle); if l.at != g.angle { l.stop = g.angle }; saved.append(l); g.pushUndo() }
            func any() -> Double { Double(Int.random(in: 0...36, using: &dice) * 5) }
            for _ in 0..<70 where !g.won {
                switch Int.random(in: 0..<12, using: &dice) {
                case 0, 1, 2:
                    guard let n = g.neighbours.randomElement(using: &dice) else { continue }
                    save(); use(); saved[saved.count - 1] = line; g.step(to: n)
                case 3, 4:
                    save(); hinge(any()); use(); g.tally.rest(at: g.angle); fell(g.rest())
                case 5, 6:   // caught, called off; the pause may melt
                    save(); hinge(any()); if g.won { continue }
                    save(); g.setAngle(any()); g.takeBack(); line = saved.removeLast(); calls += 1
                    let before = line; use(); let ev = g.rest(); if ev.isEmpty { line = before } else { fell(ev) }
                case 7:   // caught, carried on, let go
                    save(); hinge(any()); save(); hinge(any()); use(); g.tally.rest(at: g.angle); fell(g.rest())
                case 8, 9:
                    guard !saved.isEmpty else { continue }
                    g.takeBack(); line = saved.removeLast(); exact = false
                case 10:
                    if g.creaseBlock == nil { save(); use(); saved[saved.count - 1] = line; g.switchCrease(); line.at = g.angle }
                    else if g.flipBlock == nil { save(); use(); saved[saved.count - 1] = line; g.flip(); g.tally.turn(); line.made += 1 }
                default:
                    guard Int.random(in: 0..<4, using: &dice) == 0 else { continue }
                    save(); g.takeBack(); g.restart(); line = Line()
                }
                XCTAssertGreaterThanOrEqual(g.tally.count, line.made, lv.id)
                if exact { XCTAssertEqual(g.tally.count, line.made, lv.id) }
            }
        } } }
        XCTAssertGreaterThan(calls, 0)
    }
}
