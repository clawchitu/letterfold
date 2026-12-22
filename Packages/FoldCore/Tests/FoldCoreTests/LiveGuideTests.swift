import XCTest
@testable import FoldCore

/// The 「?」 of the levels where she answers (docs/plan-1.2.md C1): solved from the position as it is, whatever led there. Played here as
/// the app plays it: the page turns as a hand turns it, settles where the app lets it (`GameModel.restTarget`), and rests.
final class LiveGuideTests: XCTestCase {
    private var pack: LevelPack { get throws { try LevelPack.bundled() } }

    /// Do what one step asks. The game's own events decide what comes of it.
    private func follow(_ g: FoldGame, _ step: Guide.Kind) {
        switch step {
        case let .walk(cells): g.step(to: cells[1])
        case let .fold(a): lean(g, to: a)
        case .turn: g.flip()
        case let .face(on, a):   // ch. 12: 2 is the third page on its own crease, 3 the book with it folded, 0 laid out
            if g.board.face != 2 { g.switchCrease() }
            if on == 2 { if let a { lean(g, to: a) } } else { lean(g, to: on == 3 ? 180 : 0); if g.board.face == 2 { g.switchCrease() } }
        }
    }
    @discardableResult private func lean(_ g: FoldGame, to a: Double) -> [GameEvent] {
        var events: [GameEvent] = []
        func turn(_ to: Double) {
            while g.angle != to && !g.won {
                let was = g.angle
                events += g.setAngle(abs(to - was) <= 1 ? to : was + (to > was ? 1 : -1))
                if g.angle == was || events.contains(.laidFlat) { return }
            }
        }
        turn(a)
        if a > 90, a < g.config.foldMin, !g.won, !events.contains(.laidFlat), let w = g.rules.lockWindows(g.board, from: g.char).first(where: { a >= $0.lo - 0.5 && a <= $0.hi + 0.5 }) { turn(w.mid) }
        return events + g.rest()
    }
    /// Press 「?」 and do as it says until the letter is there. Returns the steps taken, or nil when it says there is no way.
    private func toTheEnd(_ g: FoldGame, _ what: String) -> Int? {
        for n in 0..<120 {
            if g.won { return n }
            guard let sol = g.live.route() else { return nil }
            let first = Guide.steps(sol, trifold: g.level.isTrifold, oneByOne: true).first
            guard let first else { XCTFail("\(what): a way with no step in it"); return nil }
            follow(g, first.kind)
        }
        XCTFail("\(what): the guide goes round in circles, at \(g.char) \(g.her!) \(g.angle)°"); return nil
    }

    func testFollowingItFromTheStartWins() throws {
        for lv in try pack.levels where lv.isReply {
            let g = try FoldGame(level: lv)
            XCTAssertNotNil(toTheEnd(g, lv.id), "\(lv.id): the start has a way")
        }
    }

    /// Ten moves of anybody's: then it either wins or says that there is no way, and it does not change its mind half way.
    func testFromAnywhereItWinsOrSaysThereIsNoWay() throws {
        var rng = Rng(17), won = 0, none = 0, slowest = (Duration.zero, "")
        for lv in try pack.levels where lv.isReply {
            for run in 0..<30 {
                let g = try FoldGame(level: lv)
                for _ in 0..<10 where !g.won { randomMove(g, &rng) }
                if g.won { continue }
                let t0 = ContinuousClock().now
                let first = g.live.route()
                let took = ContinuousClock().now - t0
                if took > slowest.0 { slowest = (took, "\(lv.id) run \(run)\(first == nil ? ", no way" : "")") }
                let end = toTheEnd(g, "\(lv.id) run \(run)")
                if first != nil { XCTAssertNotNil(end, "\(lv.id) run \(run): it showed a way, and there was none") }
                if end == nil { none += 1 } else { won += 1 }
            }
        }
        print("live guide: \(won) won, \(none) no way, slowest solve \(slowest.0) (\(slowest.1))")
        XCTAssertGreaterThan(won, 100); XCTAssertGreaterThan(none, 20)
    }

    /// Lost: one tap goes back to the last position that can still be won, by as many moves as the undo button would need.
    func testTheWayBackIsTheLastPositionThatCanStillBeWon() throws {
        var rng = Rng(5), lost = 0, far = 0, slowest = Duration.zero
        for lv in try pack.levels where lv.isReply {
            for run in 0..<25 {
                let g = try FoldGame(level: lv), twin = try FoldGame(level: lv)
                for k in 0..<14 where !g.won {
                    if k == 5, run % 3 == 0 { g.restart(); twin.restart(); continue }
                    var other = rng
                    g.pushUndo(); twin.pushUndo(); randomMove(g, &rng); randomMove(twin, &other)
                }
                guard !g.won, g.live.route() == nil else { continue }
                lost += 1
                let t0 = ContinuousClock().now
                let back = g.wayBack, n = back.moves()
                slowest = max(slowest, ContinuousClock().now - t0)
                let last = back.positions.lastIndex { back.canWin($0) }
                XCTAssertEqual(n, last.map { back.positions.count - $0 }, "\(lv.id) run \(run)")
                guard let n else { continue }
                far = max(far, n)
                XCTAssertTrue(g.undo(n)); for _ in 0..<n { twin.takeBack() }
                XCTAssertNotNil(g.live.route(), "\(lv.id) run \(run)")
                XCTAssertEqual(g.live, twin.live); XCTAssertEqual(g.tally, twin.tally); XCTAssertEqual(g.trail, twin.trail)
            }
        }
        print("way back: \(lost) lost, up to \(far) moves back, slowest \(slowest)")
        XCTAssertGreaterThan(lost, 10); XCTAssertGreaterThan(far, 3)
    }

    /// The broken road is told only for a board that is lost for good, as the book opens, and once.
    func testOnlyABoardLostForGoodIsToldAndOnlyOnceTheBookOpens() throws {
        var rng = Rng(9), told: [String: Int] = [:], quiet: [String: Int] = [:]
        for lv in try pack.levels where lv.isReply {
            for _ in 0..<40 {
                let g = try FoldGame(level: lv)
                for _ in 0..<14 where !g.won {
                    let was = g.stuck
                    var events: [GameEvent] = []
                    randomMove(g, &rng, &events)
                    guard events.contains(.deadEnd) else { continue }
                    told[lv.id, default: 0] += 1
                    XCTAssertFalse(was, "\(lv.id): once"); XCTAssertNotEqual(g.posture, .closed, "\(lv.id): not on the press")
                    XCTAssertNil(g.live.route(), lv.id)
                }
                if !g.won, !g.stuck, g.live.route() == nil { quiet[lv.id, default: 0] += 1 }
            }
        }
        print("told: \(told.sorted { $0.key < $1.key }), lost and quiet: \(quiet.sorted { $0.key < $1.key })")
        for id in ["turn17", "ride17", "shut17", "swap18"] { XCTAssertNil(told[id], "\(id): nothing on the board changes") }
        XCTAssertGreaterThan(told.values.reduce(0, +), 5)
        XCTAssertGreaterThan(quiet.values.reduce(0, +), 20)
    }

    /// Two shadows can lie on her square at once, and the one that carries her decides what the next fold does with her. A position that
    /// forgot which would be called lost here.
    func testItRemembersWhoseShadowCarriesHer() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["--x-SxG-", "-.x.--.-", "xx...x-x"], lamp: "LR", reply: true))
        g.setAngle(130)
        for n in [Cell(4, 1), Cell(4, 2)] { XCTAssertNotEqual(g.step(to: n), [.blocked]) }
        g.setAngle(150)
        let l = g.live, her = try XCTUnwrap(g.her), src = try XCTUnwrap(l.herRiding)
        XCTAssertEqual(her, Cell(6, 2)); XCTAssertNotEqual(src, g.shade[her], "not the shadow a fresh look finds")
        let solver = Solver(g.config)
        func can(_ herRiding: Int?) -> Bool { solver.canStillWin(g.level, board: l.board, from: l.cell, angle: l.angle, riding: l.riding, herRiding: herRiding) }
        XCTAssertTrue(can(src)); XCTAssertFalse(can(nil)); XCTAssertNotNil(l.route())
    }

    private func randomMove(_ g: FoldGame, _ rng: inout Rng) { var e: [GameEvent] = []; randomMove(g, &rng, &e) }
    private func randomMove(_ g: FoldGame, _ rng: inout Rng, _ events: inout [GameEvent]) {
        let ns = g.neighbours
        if !ns.isEmpty, rng.next(10) < 7 { events = g.step(to: ns[rng.next(ns.count)]) }
        else { events = lean(g, to: [0, 90, 100, 110, 118, 125, 133, 140, 147, 180][rng.next(10)]) }
    }
    private struct Rng { var s: UInt64; init(_ n: UInt64) { s = n }; mutating func next(_ n: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(n)) } }
}
