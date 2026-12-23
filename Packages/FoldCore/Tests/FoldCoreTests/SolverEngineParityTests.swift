import XCTest
@testable import FoldCore

/// The solver and the game agree on what a move does (fold-proto tools/parity.js, the native half): the edges the Swift solver
/// explores (a turn of the book or of the third page, a turn-over, a step), replayed in FoldGame from the same state, must end
/// in the same state: your square and hers, the angle, the face, every tile, whose shadow each rides, won or not, dead, or refused.
final class SolverEngineParityTests: XCTestCase {
    /// At most this many edges a level, taken evenly over everything the solver can reach. LF_ALL_EDGES=1: every one.
    static let edgesPerLevel = ProcessInfo.processInfo.environment["LF_ALL_EDGES"] == "1" ? Int.max / 2 : 5000
    /// The solver's own angles and the 15° steps of the buttons together.
    static let angles = Set(Solver.angles + Solver.steps15).sorted()

    func testEveryShippedLevel() throws {
        let pack = try LevelPack.bundled(), t0 = ContinuousClock().now
        var edges = 0, states = 0, differ: [String: [String]] = [:]
        for lv in pack.levels {
            let run = try Run(lv, pack.config)
            try run.go(Self.angles, limit: Self.edgesPerLevel)
            edges += run.edges; states += run.states
            if !run.bad.isEmpty { differ[lv.id] = run.bad }
        }
        print("solver = game: \(pack.levels.count) levels, \(states) states, \(edges) edges replayed, \(differ.values.map(\.count).reduce(0, +)) differ, \(ContinuousClock().now - t0)")
        for (id, bad) in differ.sorted(by: { $0.key < $1.key }) { XCTFail("\(id): \(bad.count) differ, first:\n" + bad.prefix(2).joined(separator: "\n")) }
    }

    /// Boards whose third page's crease is the meeting itself (ch. 20): no level goes there.
    func testMeetingAsTheOtherCreaseIsTaken() throws {
        var edges = 0
        for map in [["......G.WS..", "............"], [".......GW...", "S..........."]] {
            let run = try Run(Level(id: "t", map: map, trifold: true, reply: true), .standard)
            try run.go(Self.angles, limit: 5000)
            edges += run.edges
            XCTAssertTrue(run.bad.isEmpty, run.bad.prefix(2).joined(separator: "\n"))
        }
        XCTAssertGreaterThan(edges, 1000)
    }

    private final class Run {
        let level: Level, solver: Solver, chain: GridChain, game: FoldGame
        var edges = 0, states = 0, bad: [String] = []
        private var rules: Rules { solver.rules }
        init(_ level: Level, _ config: FoldConfig) throws {
            self.level = level; solver = Solver(config)
            chain = try XCTUnwrap(solver.chain(level), level.id); game = try FoldGame(level: level, config: config)
        }

        private enum Move { case turn(Double, flap: Bool), flip, step(Cell) }
        private enum End { case refused, dead, at(FoldState) }

        /// Everything the solver does from `s`.
        private func moves(_ s: FoldState, _ angles: [Double]) -> [(Move, End)] {
            func end(_ o: Solver.Outcome) -> End { switch o { case .refused: return .refused; case .dead: return .dead; case let .to(n): return .at(n) } }
            var out: [(Move, End)] = []
            for a in angles where a != s.a { out.append((.turn(a, flap: s.face == 2), end(solver.outcome(chain, s, a)))) }
            if chain.base.trifold, s.face != 2, s.a == 0 {
                for a in angles where a != (s.face == 3 ? 180 : 0) { out.append((.turn(a, flap: true), end(solver.flapOf(chain, s, a)))) }
            }
            switch solver.flipOf(chain, s) {
            case .notAllowed: out.append((.flip, .refused))
            case .crushed: out.append((.flip, .dead))
            case let .to(n): out.append((.flip, .at(n)))
            }
            let w = chain.world(s)
            let sh = rules.shadows(w, s.a)
            for n in rules.neighbours(w, Cell(s.c, s.r), rules.posture(s.a), sh) { out.append((.step(n), .at(solver.stepped(w, s, to: n, sh)))) }
            return out
        }
        private func won(_ s: FoldState) -> Bool { rules.isWin(chain.world(s), Cell(s.c, s.r), rules.posture(s.a)) }

        func go(_ angles: [Double], limit: Int) throws {
            var queue = [solver.startOf(chain)], seen = Set(queue), head = 0, all: [(FoldState, Int)] = []
            while head < queue.count {
                let s = queue[head]; head += 1
                if won(s) { continue }
                let ms = moves(s, angles)
                all.append((s, ms.count))
                for case let (_, .at(n)) in ms where seen.insert(n).inserted { queue.append(n) }
            }
            states = queue.count
            let total = all.map(\.1).reduce(0, +), every = max(1, (total + limit - 1) / limit)
            for (i, (s, _)) in all.enumerated() where i % every == 0 {
                for (move, want) in moves(s, angles) {
                    let w = say(want), g = play(s, move)
                    edges += 1
                    if w != g { bad.append("  from \(say(.at(s)))\n    \(move)\n    solver \(w)\n    game   \(g)") }
                }
            }
        }

        private func say(_ e: End) -> String {
            switch e {
            case .refused: return "refused"
            case .dead: return "dead"
            case let .at(s): return text(chain.world(s), Cell(s.c, s.r), s.a, s.src, s.herSrc, won(s))
            }
        }
        private func text(_ b: Board, _ c: Cell, _ a: Double, _ src: Int?, _ herSrc: Int?, _ won: Bool) -> String {
            func on(_ fig: Cell, _ src: Int?) -> String { won ? "" : solver.rides(b, fig, src, a).map { " on the shadow of \($0)" } ?? "" }
            return "\(c)\(on(c, src)) " + (b.her.map { "she \($0)\(on($0, herSrc)) " } ?? "") + "\(a)° face \(b.face) " + b.grid.map { String($0.map(\.rawValue)) }.joined(separator: "/") + (won ? " won" : "")
        }

        /// The same move in the game. The solver has no resting state in the third page's own view once that page lies flat or folded.
        private func play(_ s: FoldState, _ move: Move) -> String {
            game.place(chain.world(s), Cell(s.c, s.r), angle: s.a, riding: s.src, herRiding: s.herSrc)
            var events: [GameEvent] = []
            switch move {
            case let .turn(a, flap):
                if flap && game.face != 2 { events += game.switchCrease() }
                if !game.won { events += game.setAngle(a) }   // taking the crease can be the meeting
                if !stopped(events) { events += game.rest() }
                if !stopped(events) && !game.won && game.face == 2 && (a == 0 || a >= rules.config.foldMin) { events += game.switchCrease() }
            case .flip: events = game.flip()
            case let .step(n): events = game.step(to: n)
            }
            if died(events) { return "dead" }
            if stopped(events) { return "refused" }
            return text(game.board, game.char, game.angle, game.rideSrc, game.herRideSrc, game.won)
        }
        private func died(_ ev: [GameEvent]) -> Bool { ev.contains { if case .fell = $0 { return true }; if case .herFell = $0 { return true }; if case .flipCrushed = $0 { return true }; return false } }
        private func stopped(_ ev: [GameEvent]) -> Bool { died(ev) || ev.contains { if case .flapRefused = $0 { return true }; return $0 == .blocked } }
    }
}
