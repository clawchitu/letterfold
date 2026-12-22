import XCTest
@testable import FoldCore

/// An undo puts back everything, also what cannot be seen: whose shadow carries you. The same move after it ends the same way
/// (Fable's review of #10: undo forgot the stone, so a turn taken back and made again could kill where it had carried, or the reverse).
final class UndoTests: XCTestCase {
    /// All that a move can depend on, or show.
    private struct View: Equatable {
        let char: Cell, angle: Double, posture: Posture, board: Board, shade: [Cell: Int], riding: Int?, won: Bool, closedOnce: Bool, stuck: Bool, trail: [Cell], lastCloseStep: Int
        init(_ g: FoldGame) {
            char = g.char; angle = g.angle; posture = g.posture; board = g.board; shade = g.shade; riding = g.rideSrc
            won = g.won; closedOnce = g.closedOnce; stuck = g.stuck; trail = g.trail; lastCloseStep = g.lastCloseStep
        }
    }
    private static let angles = Set(Solver.angles + Solver.steps15).sorted()
    private let solver = Solver(.standard)

    /// From where `g` stands: every turn, undone and made again; and after another move, or a drag that wanders and is called off
    /// (GameModel.dragCancelled is a pushUndo, the turns, a takeBack), the turn as if that had never been. Returns the turns compared.
    private func check(_ g: FoldGame, _ name: String) -> Int {
        let here = View(g)
        func turn(_ a: Double) -> ([GameEvent], View) { let ev = g.setAngle(a) + g.rest(); return (ev, View(g)) }
        func taken(back what: String, _ move: () -> Void) {
            g.pushUndo(); move(); if what == "a drag called off" { g.takeBack() } else { g.undo() }
            XCTAssertEqual(View(g), here, "\(name): \(what), undone")
        }
        var others: [(String, () -> Void)] = [("a drag called off", { g.setAngle(180); g.setAngle(0); g.setAngle(120) })]
        if let n = g.neighbours.first { others.append(("a step to \(n)", { g.step(to: n) })) }
        if g.flipBlock == nil { others.append(("the book turned over", { g.flip() })) }
        if g.creaseBlock == nil { others.append(("the other crease", { g.switchCrease() })) }
        others.append(("starting again", { g.restart(); g.undo() }))
        var n = 0
        for (i, a) in Self.angles.enumerated() where a != here.angle {
            g.pushUndo(); let first = turn(a); g.undo()
            XCTAssertEqual(View(g), here, "\(name): to \(a)°, undone")
            let (what, move) = others[i % others.count]
            taken(back: what, move)
            g.pushUndo(); let again = turn(a); g.undo()
            if first != again { XCTFail("\(name): to \(a)°: \(first.0) \(first.1.char), after an undo (\(what)) \(again.0) \(again.1.char)") }
            n += 1
        }
        return n
    }

    /// Everything the solver reaches, with the state it came from.
    private func explore(_ lv: Level) throws -> (GridChain, [FoldState], [FoldState: FoldState]) {
        let B = try XCTUnwrap(solver.chain(lv), lv.id)
        var queue = [solver.startOf(B)], from: [FoldState: FoldState] = [:], seen = Set(queue), head = 0
        while head < queue.count {
            let s = queue[head]; head += 1
            let w = B.world(s), here = Cell(s.c, s.r)
            if solver.rules.isWin(w, here, solver.rules.posture(s.a)) { continue }
            var next = Self.angles.filter { $0 != s.a }.compactMap { solver.move(B, s, $0) }
            if case let .to(f) = solver.flipOf(B, s) { next.append(f) }
            next += solver.flaps(B, s, Self.angles).compactMap { $0 }
            next += solver.rules.neighbours(w, here, solver.rules.posture(s.a), solver.rules.shadows(w, s.a)).map { FoldState(c: $0.c, r: $0.r, a: s.a, face: s.face, g: s.g) }
            for n in next where seen.insert(n).inserted { from[n] = s; queue.append(n) }
        }
        return (B, queue.filter { !solver.rules.isWin(B.world($0), Cell($0.c, $0.r), solver.rules.posture($0.a)) }, from)
    }

    /// Every shipped level: the states in which you ride another shadow than a fresh look would find, and a spread of the others.
    func testAMoveUndoneAndRepeatedEndsTheSame() throws {
        let pack = try LevelPack.bundled(), t0 = ContinuousClock().now
        var states = 0, riding = 0, turns = 0
        for lv in pack.levels {
            let (B, all, _) = try explore(lv), g = try FoldGame(level: lv, config: pack.config)
            let own = all.filter { $0.src != nil }, rest = all.filter { $0.src == nil }
            let picked = Array(own.prefix(100)) + stride(from: 0, to: rest.count, by: max(1, rest.count / 50)).map { rest[$0] }
            for s in picked {
                let w = B.world(s), at = Cell(s.c, s.r)
                g.place(w, at, angle: s.a, riding: s.src ?? (w[at].isFloor ? nil : solver.rules.shadows(w, s.a)[at]))
                turns += check(g, "\(lv.id) at \(at), \(s.a)°, riding \(s.src.map { "\($0)" } ?? "-")")
            }
            states += picked.count; riding += min(100, own.count)
        }
        print("undo: \(pack.levels.count) levels, \(states) states (\(riding) on a remembered shadow), \(turns) turns repeated, \(ContinuousClock().now - t0)")
        XCTAssertGreaterThan(riding, 20)
    }

    /// The levels where it showed, played from the start as the app plays them.
    func testNamedLevelsFromTheStart() throws {
        for id in ["stoneRain", "pressedFlower", "twolamps", "late", "settle", "bend", "take16"] {
            let lv = try level(id), (_, all, from) = try explore(lv)
            let own = all.filter { $0.src != nil }
            XCTAssertFalse(own.isEmpty, id)
            for s in own.prefix(5) {
                var route = [s]; while let p = from[route[0]] { route.insert(p, at: 0) }
                let g = try FoldGame(level: lv)
                for (p, n) in zip(route, route.dropFirst()) {
                    g.pushUndo()
                    if n.face != p.face { g.flip() } else if n.a != p.a { g.setAngle(n.a); g.rest() } else { g.step(to: Cell(n.c, n.r)) }
                }
                XCTAssertEqual([g.char.c, g.char.r, Int(g.angle), g.rideSrc], [s.c, s.r, Int(s.a), s.src], id)
                _ = check(g, "\(id) from the start")
            }
        }
    }

    /// The two routes of the review.
    func testTheReviewsRoutes() throws {
        let t = try FoldGame(level: level("take16"))
        t.setAngle(125); t.rest()
        for c in [Cell(2, 4), Cell(2, 3), Cell(2, 2)] { XCTAssertNotEqual(t.step(to: c), [.blocked]) }
        t.setAngle(140); t.rest()
        t.pushUndo(); let falls = t.setAngle(120)
        XCTAssertTrue(falls.contains(.fell(crushed: false)))
        t.undo(); XCTAssertEqual(t.setAngle(120), falls)

        let b = try FoldGame(level: level("bend"))
        b.walk(to: Cell(5, 3)); b.setAngle(180); b.rest(); b.walk(to: Cell(3, 3)); b.setAngle(120); b.rest()
        b.walk(to: Cell(3, 1)); b.setAngle(100); b.rest(); XCTAssertEqual(b.char, Cell(3, 1))
        b.pushUndo(); let stands = b.setAngle(120), at = b.char
        XCTAssertFalse(stands.contains(.fell(crushed: false)))
        b.undo(); XCTAssertEqual(b.setAngle(120), stands); XCTAssertEqual(b.char, at)
    }

    // MARK: an undo never lands where the rest it owes would drown her

    private func fell(_ ev: [GameEvent]) -> Bool { ev.contains { if case .fell = $0 { return true }; return false } }

    /// 13-1: rests at 105° and 130°, out onto the shadow over the water at (1,0); on to 140° and, before the pause is over, flat.
    /// At 140° the rest that never came would drown her: one undo goes back to 130°, where she is safe.
    func testUndoPassesAPositionThatWouldDrownHer() throws {
        let g = try FoldGame(level: level("ice"))
        for a in [105.0, 130] { g.pushUndo(); g.setAngle(a); g.rest(); g.tally.rest(at: a) }
        g.pushUndo(); g.walk(to: Cell(1, 0)); XCTAssertEqual(g.char, Cell(1, 0)); XCTAssertEqual(g.board[1, 0], .water)
        let safe = View(g)
        g.pushUndo(); XCTAssertFalse(fell(g.setAngle(140))); XCTAssertEqual(g.restDue(), .afterPause)
        g.pushUndo(); XCTAssertFalse(fell(g.setAngle(0))); g.rest(); g.tally.rest(at: 0)
        XCTAssertEqual(g.tally.count, 3)
        g.undo()
        XCTAssertEqual(View(g), safe)
        XCTAssertEqual(g.restDue(afterUndo: true), .none, "130° has had its rest")
        XCTAssertEqual(g.tally.count, 3, "an undo gives no fold back, one move or two")
        g.undo(); XCTAssertEqual(g.char, g.board.start); XCTAssertEqual(g.angle, 130)
        g.undo(); XCTAssertEqual(g.angle, 105)
        g.undo(); XCTAssertEqual(g.angle, 0); XCTAssertFalse(g.canUndo); XCTAssertFalse(g.undo())
    }

    /// Every such place of the shipped levels: she rides over water, turns on without a rest, and on again; once with two of them in a row.
    func testNoUndoDrownsHer() throws {
        let pack = try LevelPack.bundled()
        var found: Set<String> = [], cases = 0, rows = 0
        for lv in pack.levels where lv.hasIce {
            let (B, all, _) = try explore(lv), g = try FoldGame(level: lv, config: pack.config)
            for s in all where B.world(s)[Cell(s.c, s.r)] == .water {
                let w = B.world(s), at = Cell(s.c, s.r), src = s.src ?? solver.rules.shadows(w, s.a)[at]
                for a1 in Self.angles where a1 != s.a && solver.rules.lit(a1) { for row in [false, true] {
                    g.place(w, at, angle: s.a, riding: src)
                    let safe = View(g)
                    g.pushUndo()
                    if fell(g.setAngle(a1)) || g.won || !drowns(g) { continue }
                    found.insert(lv.id); cases += 1
                    // a second one on top, if there is one, then the move that is taken back
                    if row, let a2 = Self.angles.first(where: { a2 in
                        guard a2 != a1, solver.rules.lit(a2) else { return false }
                        g.pushUndo()
                        if !fell(g.setAngle(a2)), !g.won, drowns(g) { return true }
                        g.takeBack(); return false
                    }) { rows += 1; XCTAssertEqual(g.angle, a2) }
                    g.pushUndo(); g.setAngle(0); g.rest()
                    g.undo()
                    XCTAssertEqual(View(g), safe, "\(lv.id) \(at) \(s.a)° → \(a1)°")
                    XCTAssertEqual(g.restDue(afterUndo: true), .none)
                    XCTAssertFalse(g.canUndo)
                } }
            }
        }
        print("undo past a drowning: \(cases) places in \(found.sorted()), \(rows) with two in a row")
        XCTAssertTrue(found.isSuperset(of: ["ice", "thaw", "shade", "take", "bend", "take15", "spring", "look", "river"]), "\(found)")
    }
    /// The rest here would drown her (played, then taken back).
    private func drowns(_ g: FoldGame) -> Bool { g.pushUndo(); defer { g.takeBack() }; return g.rest().contains(.drowned) }

    /// A position that owes a rest she would survive is not passed: undo stops there and the ice melts (issue #4 stays fixed).
    func testUndoStopsWhereTheOwedRestIsHarmless() throws {
        let g = try FoldGame(level: Level(id: "t", map: ["S~.--..x", "---Gx---"]))
        g.pushUndo(); g.setAngle(110); g.pushUndo(); g.setAngle(140)
        g.undo()
        XCTAssertEqual(g.angle, 110); XCTAssertEqual(g.restDue(afterUndo: true), .afterPause)
        XCTAssertEqual(g.rest(), [.melted([Cell(1, 0)]), .lost])
    }

    /// A drag called off ends where it began, also where the rest that the finger put off will drown her: it is still owed.
    func testACalledOffDragGoesNoFurtherBack() throws {
        let g = try FoldGame(level: level("ice"))
        for a in [105.0, 130] { g.pushUndo(); g.setAngle(a); g.rest() }
        g.pushUndo(); g.walk(to: Cell(1, 0)); g.pushUndo(); g.setAngle(140)
        let began = View(g)
        g.pushUndo(); g.setAngle(100); g.setAngle(150); g.takeBack()
        XCTAssertEqual(View(g), began)
        XCTAssertEqual(g.restDue(afterUndo: true), .afterPause)
        g.undo(); XCTAssertEqual(g.angle, 130, "the undo swipe that follows goes past it")
    }

    /// One undo, one move, when every move has had its rest: a deterministic player on every shipped level.
    func testAnOrdinaryUndoGoesBackOneMove() throws {
        let pack = try LevelPack.bundled()
        for (k, lv) in pack.levels.enumerated() {
            let g = try FoldGame(level: lv, config: pack.config)
            var x = UInt64(k + 1), views = [View(g)]
            func roll(_ n: Int) -> Int { x = x &* 6364136223846793005 &+ 1442695040888963407; return Int((x >> 33) % UInt64(n)) }
            while views.count < 25 && !g.won {
                g.pushUndo()
                switch roll(10) {
                case 0: g.restart(); g.dropUndo()   // it pushes by itself
                case 1 where g.flipBlock == nil: g.flip()
                case 1 where g.creaseBlock == nil: g.switchCrease()
                case 2...6 where !g.neighbours.isEmpty: g.step(to: g.neighbours[roll(g.neighbours.count)])
                default: g.setAngle(Self.angles[roll(Self.angles.count)]); g.rest()
                }
                views.append(View(g))
            }
            for v in views.reversed().dropFirst() { XCTAssertTrue(g.undo()); XCTAssertEqual(View(g), v, lv.id) }
            XCTAssertFalse(g.canUndo, lv.id)
        }
    }

    private func level(_ id: String) throws -> Level { try XCTUnwrap(LevelPack.bundled().levels.first { $0.id == id }, id) }
}
