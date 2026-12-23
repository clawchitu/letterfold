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
        case .turn: g.flip()
        case let .fold(a) where g.board.face == 2 && (a == 0 || a >= g.config.foldMin): XCTFail("the third page's view is left by its crease, not \(a)")
        case let .fold(a): lean(g, to: a)
        case let .face(on, a):   // ch. 12: 2 is the third page on its own crease, 3 the book with it folded, 0 laid out
            if g.board.face != 2 { g.switchCrease() }
            if on == 2 { if let a { lean(g, to: a) } } else { lean(g, to: on == 3 ? 180 : 0); if g.board.face == 2 { g.switchCrease() } }
        }
    }
    /// The third page falls back to 30° each time it is pushed further onto a figure under it.
    private func stopped(_ events: [GameEvent]) -> Bool { events.contains { if case .flapRefused = $0 { true } else { false } } }
    @discardableResult private func lean(_ g: FoldGame, to a: Double) -> [GameEvent] {
        var events: [GameEvent] = []
        func turn(_ to: Double) {
            while g.angle != to && !g.won {
                let was = g.angle
                let now = g.setAngle(abs(to - was) <= 1 ? to : was + (to > was ? 1 : -1))
                events += now
                if g.angle == was || events.contains(.laidFlat) || stopped(now) { return }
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
            for run in 0..<(lv.isTrifold ? 10 : 30) {   // three pages take the solver ten times as long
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

    /// The same where the finger has caught the page on its way, again and again: an undo to there would let it turn on, sometimes to a death or
    /// into a corner, though from where it was caught the level could still be won. No further back than needed all the same.
    func testTheWayBackPastAPageCaughtOnItsWay() throws {
        var rng = Rng(23), lost = 0, uneven = 0
        for lv in try pack.levels where lv.isReply {
            for run in 0..<40 {
                let g = try FoldGame(level: lv)
                for _ in 0..<14 where !g.won {
                    if rng.next(10) < 4 {
                        // off to `to`, caught at `at`, and on from there
                        let to = [0.0, 180][rng.next(2)], at = [40.0, 95, 105, 115, 125, 135, 145][rng.next(7)]
                        g.pushUndo()
                        var dead = false
                        while g.angle != at, !dead {
                            let was = g.angle
                            let now = g.setAngle(abs(at - was) <= 1 ? at : was + (at > was ? 1 : -1))
                            dead = now.contains(.laidFlat)
                            if stopped(now) { break }
                        }
                        if dead { continue }
                        g.pushUndo(goingTo: to)
                    } else { g.pushUndo() }
                    randomMove(g, &rng)
                }
                guard !g.won, g.live.route() == nil else { continue }
                lost += 1
                let back = g.wayBack, can = back.positions.map { back.canWin($0) }
                XCTAssertEqual(back.moves(), can.lastIndex(of: true).map { can.count - $0 }, "\(lv.id) run \(run)")
                if zip(can, can.dropFirst()).contains(where: { !$0 && $1 }) { uneven += 1 }
            }
        }
        print("way back, caught pages: \(lost) lost, \(uneven) of them with a lost position before one that can be won")
        XCTAssertGreaterThan(lost, 30); XCTAssertGreaterThan(uneven, 3)
    }

    /// Asked to stop, neither search goes on: what it returns is thrown away.
    func testASearchNobodyWaitsForStops() throws {
        let g = try FoldGame(level: XCTUnwrap(try pack.levels.first { $0.id == "before20" }))
        var asked = 0
        XCTAssertNil(g.live.route { asked += 1; return true }); XCTAssertLessThanOrEqual(asked, 2)
        g.pushUndo(); g.setAngle(30)
        XCTAssertNil(g.wayBack.moves { true })
        // a way so short that the search is over before it would ask: called off before it begins, or while it runs, there is no answer either
        let near = try FoldGame(level: Level(id: "t", map: [".S.....G", "........"], reply: true)).live
        XCTAssertNotNil(near.route())
        var begun = 0
        XCTAssertNil(near.route { true }); XCTAssertNil(near.route { begun += 1; return begun > 1 })
    }

    /// The broken road is told only for a board that is lost for good, as the book lies flat, and once for each break. Played as the app
    /// does: asked each time the page has come to rest flat.
    func testOnlyABoardLostForGoodIsToldAndOnlyOnceTheBookLiesFlat() throws {
        var rng = Rng(9), told: [String: Int] = [:], unpressed: [String: Int] = [:], quiet: [String: Int] = [:], slowest = Duration.zero
        for lv in try pack.levels where lv.isReply {
            for _ in 0..<(lv.isTrifold ? 15 : 40) {
                let g = try FoldGame(level: lv)
                var pressed = false
                for _ in 0..<16 where !g.won {
                    var events: [GameEvent] = []
                    g.pushUndo(); randomMove(g, &rng, &events)
                    XCTAssertFalse(events.contains(.deadEnd), "\(lv.id): never in the middle of a move")
                    if g.posture == .closed { pressed = true }
                    guard g.angle == 0, let road = g.lostRoad else { continue }
                    let t0 = ContinuousClock().now, lost = road.isLost()
                    slowest = max(slowest, ContinuousClock().now - t0)
                    guard lost else { continue }
                    g.noteLost(); told[lv.id, default: 0] += 1
                    if !pressed { unpressed[lv.id, default: 0] += 1 }
                    XCTAssertNil(g.live.route(), lv.id); XCTAssertNil(g.lostRoad, "\(lv.id): once")
                }
                if !g.won, !g.stuck, g.live.route() == nil { quiet[lv.id, default: 0] += 1 }
            }
        }
        print("told: \(told.sorted { $0.key < $1.key }), never pressed: \(unpressed.sorted { $0.key < $1.key }), lost and quiet: \(quiet.sorted { $0.key < $1.key }), slowest \(slowest)")
        for id in ["turn17", "ride17", "shut17", "swap18"] { XCTAssertNil(told[id], "\(id): nothing on the board changes") }
        XCTAssertGreaterThan(unpressed["brake18"] ?? 0, 0, "a stone rolled into the road, the book never shut")
        XCTAssertGreaterThan(quiet.values.reduce(0, +), 20)
    }

    /// Taken back to before the break it can break, and be said, again; taken back only as far as the same broken board it is not news.
    func testEachBreakIsToldOnce() throws {
        let g = try FoldGame(level: Level(id: "t", map: [".gS..gx.", "..gx.x..", "..x..xGg"], reply: true))
        g.pushUndo(); g.setAngle(180); g.rest()
        XCTAssertNil(g.lostRoad, "not on the press")
        g.pushUndo(); g.setAngle(0); g.rest()
        XCTAssertTrue(try XCTUnwrap(g.lostRoad).isLost())
        let ns = g.neighbours; XCTAssertFalse(ns.isEmpty)
        let asked = try XCTUnwrap(g.lostRoad)
        g.pushUndo(); g.step(to: ns[0])
        XCTAssertTrue(asked.sameBoard(g.lostRoad), "a step while it was worked out: the answer still holds")
        g.noteLost(); XCTAssertNil(g.lostRoad)
        g.takeBack(); XCTAssertTrue(g.stuck, "the same broken board"); g.takeBack(); XCTAssertTrue(g.stuck)
        g.takeBack(); XCTAssertFalse(g.stuck, "whole again")
        g.pushUndo(); g.setAngle(180); g.setAngle(0); g.rest()
        XCTAssertTrue(try XCTUnwrap(g.lostRoad).isLost())
    }

    /// Whichever of its pages the book shows, a board that only looks different is not a broken one.
    func testAnotherPageUpIsNotABrokenRoad() throws {
        var asked = 0
        for lv in try pack.levels where lv.isReply && lv.isTrifold {
            let g = try FoldGame(level: lv)
            g.switchCrease(); g.setAngle(180); g.switchCrease()
            if g.board.face == 0 || g.angle != 0 { continue }
            asked += 1
            XCTAssertNil(g.lostRoad, lv.id)
        }
        print("another page up: \(asked) levels asked")
        XCTAssertGreaterThan(asked, 0)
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
        if g.level.isTrifold, g.creaseBlock == nil, rng.next(10) < 2 { events = g.switchCrease(); return }
        if !ns.isEmpty, rng.next(10) < 7 { events = g.step(to: ns[rng.next(ns.count)]) }
        else { events = lean(g, to: [0, 90, 100, 110, 118, 125, 133, 140, 147, 180][rng.next(10)]) }
    }
    private struct Rng { var s: UInt64; init(_ n: UInt64) { s = n }; mutating func next(_ n: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(n)) } }
}

/// Ch. 20: the third page's own crease in hand, and the way out is on the book's.
extension LiveGuideTests {
    private func steps(_ g: FoldGame) throws -> [Guide.Step] { Guide.steps(try XCTUnwrap(g.live.route()), trifold: true, oneByOne: true) }

    func testTheOtherCreaseInHandIsPutDownFirst() throws {
        for lv in try LevelPack.bundled().levels where lv.isReply && lv.isTrifold {
            // laid flat
            let g = try FoldGame(level: lv), book = try steps(g)
            g.switchCrease()
            guard !g.won else { continue }
            let route = try XCTUnwrap(g.live.route()), first = Guide.State(route[0])
            XCTAssertEqual(first, Guide.State(cell: g.char, angle: 0, face: 2, her: g.her), "\(lv.id): it begins where they stand, in this view")
            let there = Guide.steps(route, trifold: true, oneByOne: true)
            if case .face = book[0].kind { XCTAssertEqual(there.count, book.count, lv.id) }
            else { XCTAssertEqual(there[0].kind, .face(0, nil), lv.id); XCTAssertEqual(there.dropFirst().map(\.kind), book.map(\.kind), lv.id) }
            // folded all the way, before it lets go by itself
            guard g.creaseBlock == nil else { continue }
            _ = g.setAngle(180)
            guard g.board.face == 2, g.angle == 180, !g.won, let folded = g.live.route() else { continue }
            XCTAssertEqual(Guide.State(folded[0]).face, 2, lv.id)
            let k = Guide.steps(folded, trifold: true, oneByOne: true)[0].kind
            if case let .face(f, _) = k { XCTAssertTrue([0, 3].contains(f), lv.id) } else if case let .fold(a) = k { XCTAssertTrue(a > 0 && a < 180, lv.id) } else { XCTFail("\(lv.id): \(k)") }
            // half way: down or flat, never an angle of the book's
            _ = g.setAngle(125)
            if let half = g.live.route(), g.angle == 125 { XCTAssertEqual(Guide.State(half[0]).face, 2, lv.id) }
        }
    }
}
