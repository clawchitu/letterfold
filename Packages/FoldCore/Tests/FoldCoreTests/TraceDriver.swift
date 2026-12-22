import Foundation
import FoldCore   // not @testable: the replay goes through what the app can see

/// Plays one trajectory of the prototype's fixtures in FoldGame, the way GameModel plays it (fold-proto docs/trace-format.md is
/// the format; the § numbers below are its sections). It says after every action what the format says: outcome, events, state.
struct TraceDriver {
    /// The state of §4, field by field.
    struct State: Equatable {
        var c = 0, r = 0, hc = -1, hr = -1, angle = 0.0, face = 0, grid: UInt32 = 0, shade: UInt32 = 0, neighbours = "", flags = 0
        static let names = ["c", "r", "hc", "hr", "a", "face", "gh", "sh", "nb", "flags"]
        var fields: [String] { ["\(c)", "\(r)", "\(hc)", "\(hr)", "\(angle)", "\(face)", "\(grid)", "\(shade)", "\"\(neighbours)\"", "\(flags)"] }
    }
    struct Result: Equatable { var outcome: String, events: [String], state: State, grid: [String] }

    let game: FoldGame
    private var rules: Rules { game.rules }

    init(level: Level) throws { game = try FoldGame(level: level) }

    // MARK: §2 actions

    mutating func act(_ x: TraceFile.Action) throws -> Result {
        var events: [String] = [], refused: String?
        switch x {
        case let .turn(a, rests):
            // GameModel.dragBegan / foldTo push, setAngle drives, arrived → restIce rests. The app skips the push on a button that
            // lands where the book already is, and drops it after a drag that changed nothing; the format keeps every one (§10).
            game.pushUndo()
            let figure = game.char, evs = game.setAngle(a)
            for case let .flapRefused(why) in evs { refused = "flap:\(why)" }
            events = names(evs, from: figure)
            if rests { let at = game.char; events += names(game.rest(), from: at) }
        case let .step(dc, dr):   // GameModel.step(_:)
            if let no = walkRefusal { refused = no; break }
            let here = game.char
            guard game.neighbour(dc: dc, dr: dr) != nil else {
                refused = rules.stepBlock(game.board, here, dc, dr, game.posture, game.shade)?.why.rawValue ?? "none"; break
            }
            game.pushUndo()
            events = names(game.step(dc: dc, dr: dr), from: here)
        case let .walk(cell):   // GameModel.tap → walk(_ path:)
            if let no = walkRefusal { refused = no; break }
            guard let path = game.path(to: cell) else {
                refused = rules.pathBlock(game.board, from: game.char, to: cell, game.posture, game.shade)?.why.rawValue ?? "none"; break
            }
            game.pushUndo()
            for n in path {
                let evs = game.step(to: n)
                if evs == [.blocked] { refused = "gap"; break }
                if case .refusedTogether = evs.last { refused = "together"; break }   // she has moved since the path was found
                events += names(evs, from: n)
                if game.won { break }
            }
        case .flip:   // GameModel.flipBook
            if let why = game.flipBlock { refused = "flip:\(why)"; break }
            game.pushUndo()
            events = names(game.flip(), from: game.char)
        case .crease:   // GameModel.switchCrease
            if let why = game.creaseBlock { refused = Self.name(why); break }
            game.pushUndo()
            events = names(game.switchCrease(), from: game.char)
        // GameModel.undo asks FoldGame.undo, which goes on past a position whose owed rest would drown her; that rest is the app's
        // (its pause), the prototype has none after an undo, and the format's `u` is exactly the last save
        case .undo: if !game.takeBack() { refused = "empty" }
        case .restart: game.restart()   // GameModel.restart (it pushes by itself); the app refuses it on an untouched level, the format does not
        }
        let died = events.first { $0.hasPrefix("die:") }
        let outcome = game.won ? "win" : died.map { "dead:" + $0.dropFirst(4) } ?? refused.map { "no:" + $0 } ?? "ok"
        return Result(outcome: outcome, events: events, state: state, grid: grid)
    }

    /// §8: no walking in the third page's own view while it lies folded, nor from the left page lying aside. FoldGame would let
    /// you; the app refuses it (GameModel.flapWalkBlock, asked by tap and step).
    private var walkRefusal: String? {
        guard game.onFlap else { return nil }
        return game.posture == .closed ? "folded" : game.char.c < 0 ? "aside" : nil
    }

    private static func name(_ why: FoldGame.CreaseBlock) -> String {
        switch why {
        case .notTrifold: return "crease:single"
        case .bookFirst: return "crease:bookFirst"
        case .flapFirst: return "crease:flapFirst"
        case let .flap(b): return "flap:" + (b?.rawValue ?? "gap")
        }
    }

    // MARK: §4 state

    var grid: [String] { game.board.grid.map { String($0.map(\.rawValue)) } }
    var state: State {
        func byCell(_ a: Cell, _ b: Cell) -> Bool { (a.c, a.r) < (b.c, b.r) }
        let shade = game.shade.sorted { byCell($0.key, $1.key) }.map { cell, src in
            "\(cell)>" + (src == Rules.gateSource ? "A" : src == Rules.mirrorSource ? "m" : "\(src)")
        }
        return State(c: game.char.c, r: game.char.r, hc: game.her?.c ?? -1, hr: game.her?.r ?? -1, angle: game.angle, face: game.face, grid: Self.fnv(grid.joined(separator: "/")),
                     shade: shade.isEmpty ? 0 : Self.fnv(shade.joined(separator: ";")),
                     neighbours: walkRefusal != nil ? "" : game.neighbours.sorted(by: byCell).map(\.description).joined(separator: ";"),
                     flags: (game.won ? 1 : 0) + (game.closedOnce ? 2 : 0) + (game.posture == .closed ? 4 : 0))
    }
    static func fnv(_ text: String) -> UInt32 { text.utf8.reduce(2166136261) { ($0 ^ UInt32($1)) &* 16777619 } }

    // MARK: §5 events

    /// `from`: where the figure stood before them (FoldGame has already moved it on). Only a crush needs it: which page it stood
    /// on says whether a stone or the glue killed it, as GameModel.handle tells the two apart.
    private func names(_ events: [GameEvent], from: Cell) -> [String] {
        var out: [String] = [], here = from, cause: String?
        for e in events {
            switch e {
            case let .rolled(rolls):
                for x in rolls {
                    out.append("roll:\(x.from)>\(x.to)" + (x.slid > 0 ? ":s\(x.slid)" : "") + (x.sank == .water ? ":w" : x.sank == .ice ? ":i" : x.filled ? ":f" : ""))
                }
            case let .slid(to): out.append("slide:\(to)"); here = to
            case .offBook: cause = "off"
            case .drowned: cause = "melt"
            case let .fell(crushed):
                out.append("die:" + (cause ?? (crushed ? (rules.isRight(here.c) ? "glue" : "stone") : "fell")))
                cause = nil; here = game.board.start
            case let .flipCrushed(why): out.append("die:\(why)")
            case let .stamped(s): out.append(Self.name(s))
            case let .carried(to): out.append("carry:\(to)"); here = to
            case let .melted(cells): out.append("melt:" + Self.list(cells))
            case let .froze(cells): out.append("froze:\(cells.count)")
            case let .stepped(to): out.append("step:\(to)"); here = to
            case let .herStepped(to): out.append("her:\(to)")
            case .herWaited: out.append("herWait")
            case let .herSlid(to): out.append("herSlide:\(to)")
            case let .herCarried(to): out.append("herCarry:\(to)")
            case let .herFell(why): out.append("die:her" + why.rawValue.capitalized); here = game.board.start
            // no counterpart in the fixtures (§5): the outcome or the state says it, or it is only for the ear
            case .won, .met, .refusedTogether, .postureChanged, .connected, .goalInReach, .lost, .shadeChanged, .blocked, .deadEnd, .flipped, .creased, .flapRefused, .laidFlat: break
            }
        }
        return out
    }
    private static func list(_ cells: [Cell]) -> String { cells.map(\.description).joined(separator: ";") }
    private static func name(_ s: Rules.Stamp) -> String {
        let pair = s.cells.map(\.description).joined(separator: ">")
        switch s.kind {
        case .bleed, .freeze: return "\(s.kind):\(s.cells.count)"
        case .crack: return "crack:" + list(s.cells)
        case .seal: return "seal:" + s.cells.map(\.description).joined(separator: "|")
        case .door, .glue: return "\(s.kind):" + pair
        case .ink: return "ink:" + pair + (s.wet ? ":wet" : "")
        case .crane: return "crane:" + pair + (s.inked ? ":i" : s.glued ? ":g" : "")
        }
    }
}

/// A fixture file (§1): the header, then trajectories. What an action line leaves out is filled in from the line before.
struct TraceFile {
    enum Action { case turn(Double, rests: Bool), step(Int, Int), walk(Cell), flip, crease, undo, restart }
    struct Line { var text: String, action: Action, want: TraceDriver.Result }
    struct Trajectory { var name: String, level: Level, start: TraceDriver.State, lines: [Line] = [] }
    let proto: String
    var trajectories: [Trajectory] = []

    struct Bad: Error, CustomStringConvertible { var description: String }

    private enum Value: Decodable {
        case number(Double), text(String)
        init(from d: Decoder) throws {
            let c = try d.singleValueContainer()
            if let n = try? c.decode(Double.self) { self = .number(n) } else { self = .text(try c.decode(String.self)) }
        }
        var number: Double? { if case let .number(n) = self { return n }; return nil }
        var text: String? { if case let .text(s) = self { return s }; return nil }
    }
    private struct Raw: Decodable {
        var v: Int?, proto: String?, sub: Double?   // header
        var t: String?, level: Level?               // opening
        var x: [Value]?, o: String?, e: [String]?, s: [Value]?, g: [String]?
    }

    init(_ url: URL) throws {
        let decoder = JSONDecoder()
        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        func bad(_ i: Int, _ why: String) -> Bad { Bad(description: "\(url.lastPathComponent):\(i + 1): \(why)") }
        guard let first = lines.first, case let head = try decoder.decode(Raw.self, from: Data(first.utf8)), let proto = head.proto else { throw bad(0, "no header") }
        guard head.v == 1, head.sub == FoldGame.subStep else { throw bad(0, "format \(head.v ?? -1), sub-step \(head.sub ?? -1)") }
        self.proto = proto
        var state = TraceDriver.State(), grid: [String] = []
        for (i, line) in lines.enumerated().dropFirst() {
            let raw = try decoder.decode(Raw.self, from: Data(line.utf8))
            if let s = raw.s { state = try Self.state(s) ?? { throw bad(i, "state") }() }
            if let t = raw.t, let level = raw.level {
                grid = level.map
                trajectories.append(Trajectory(name: t, level: level, start: state))
            } else if let x = raw.x, !trajectories.isEmpty {
                if let g = raw.g { grid = g }
                guard let action = Self.action(x) else { throw bad(i, "action") }
                let want = TraceDriver.Result(outcome: raw.o ?? "ok", events: raw.e ?? [], state: state, grid: grid)
                trajectories[trajectories.count - 1].lines.append(Line(text: String(line), action: action, want: want))
            } else { throw bad(i, "neither an opening nor an action") }
        }
    }
    private static func state(_ s: [Value]) -> TraceDriver.State? {
        guard s.count == 10, let nb = s[8].text else { return nil }
        let n = s.map { $0.number ?? 0 }
        return .init(c: Int(n[0]), r: Int(n[1]), hc: Int(n[2]), hr: Int(n[3]), angle: n[4], face: Int(n[5]), grid: UInt32(n[6]), shade: UInt32(n[7]), neighbours: nb, flags: Int(n[9]))
    }
    private static func action(_ x: [Value]) -> Action? {
        let n = x.dropFirst().compactMap(\.number)
        switch (x.first?.text, n.count) {
        case ("a", 1): return .turn(n[0], rests: true)
        case ("m", 1): return .turn(n[0], rests: false)
        case ("s", 2): return .step(Int(n[0]), Int(n[1]))
        case ("w", 2): return .walk(Cell(Int(n[0]), Int(n[1])))
        case ("f", 0): return .flip
        case ("c", 0): return .crease
        case ("u", 0): return .undo
        case ("r", 0): return .restart
        default: return nil
        }
    }
}
