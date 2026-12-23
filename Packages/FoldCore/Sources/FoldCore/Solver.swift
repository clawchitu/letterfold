import Foundation

/// A point of the search: the figure's cell, the hinge angle (fold degrees), which face of the right leaf faces the
/// left page, and `g`, an index into the level's grid chain (check.js keys states the same way: c, r, a, face, g).
/// g > 0 means the book has been closed (the old `st` bit). `src`: whose shadow the figure rides (`Rules.shadows` values), only when a
/// fresh look at its square would find another one (check.js rideOf: two stones may shade one square, and a pause must not change
/// which of them carries you). A step forgets it. `her`, `herSrc`: the same for her, on a level where she answers (vol. 5, check.js hc, hr, hsrc).
struct FoldState: Hashable, Sendable {
    var c: Int; var r: Int; var a: Double; var face: Int = 0; var g: Int = 0; var src: Int? = nil
    var her: Cell? = nil; var herSrc: Int? = nil
    var st: Int { g > 0 ? 1 : 0 }
}

/// The board's grids as a chain of presses (check.js `grids`): press(g, face) is grid g after the left page is pressed
/// against the page of `face` (a close, or a turn of the closed book). Pressed grids are deduplicated by content among
/// themselves but never with grid 0. Two-page levels without wet ink only ever see g 0 and 1; wet ink grows a ring per press until it saturates.
final class GridChain: @unchecked Sendable {
    private(set) var table: [Board]
    private var sig: [[[Tile]]: Int] = [:]
    private var memo: [Int: Int] = [:]
    let rules: Rules
    var base: Board { table[0] }
    var pages: Int { table[0].pages }
    init(_ base: Board, _ rules: Rules) {
        var b = base; b.face = 0; table = [b]; self.rules = rules
        ice = b.grid.contains { $0.contains(.ice) || $0.contains(.water) }
    }
    func press(_ g: Int, _ face: Int) -> Int {
        let k = g * 4 + face   // faces 0–1 (ch. 6), 2–3 (trifold, ch. 12)
        if let m = memo[k] { return m }
        var b = table[g]; b.face = face
        let ev = rules.stamp(&b)
        flights[k] = Dictionary(ev.compactMap { e in e.to.map { (e.cells[0], $0) } }, uniquingKeysWith: { a, _ in a })
        b.face = 0
        let idx: Int
        if let i = sig[b.grid] { idx = i } else { idx = table.count; table.append(b); sig[b.grid] = idx }
        memo[k] = idx
        return idx
    }
    /// Vol. 3 ch. 10 (check.js grids().carry): the figure's cell after press(g, face) — carried by the crane it stood on,
    /// or unchanged. The grid a press makes does not depend on where the figure stands, so flights sit beside the memo.
    private var flights: [Int: [Cell: Cell]] = [:]
    func carry(_ g: Int, _ face: Int, _ fig: Cell) -> Cell {
        _ = press(g, face)
        return flights[g * 4 + face]?[fig] ?? fig
    }
    /// The lifted page passed upright (vol. 3 ch. 9, check.js grids().roll): grid g with the loose stones on the page of
    /// `face` rolled, unless the figure holds one, or she does (vol. 5 ch. 18). Keyed on their cells only when they stand on the
    /// facing page — on the left page they are in nobody's way. No roll: g itself.
    private struct RollKey: Hashable { let g: Int, face: Int, held: Cell?, her: Cell?, noSlide: Bool }
    private var rollMemo: [RollKey: Int] = [:]
    func roll(_ g: Int, _ face: Int, _ fig: Cell, her: Cell? = nil, noSlide: Bool = false) -> Int {
        let held: Cell? = rules.isRight(fig.c) ? fig : nil, hers = her.flatMap { rules.isRight($0.c) ? $0 : nil }
        let k = RollKey(g: g, face: face, held: held, her: hers, noSlide: noSlide)
        if let m = rollMemo[k] { return m }
        var b = table[g]; b.face = face; b.her = hers
        let ev = rules.roll(&b, fig: held, noSlide: noSlide)
        if ev.isEmpty { rollMemo[k] = g; return g }
        b.face = 0; b.her = table[g].her
        let idx = store(b)
        rollMemo[k] = idx
        return idx
    }
    /// Vol. 4 ch. 13 (check.js grids().melt / freeze): the rest at fold angle `a` melts the lit page's unshadowed ice;
    /// laid flat, the water freezes back. A frozen board identical to the drawn one is grid 0 again (the melt is
    /// reversible, and the state space must not double). No change: g itself.
    let ice: Bool
    private struct MeltKey: Hashable { let g: Int, face: Int, a: Double, noShelter: Bool }
    private var meltMemo: [MeltKey: Int] = [:], freezeMemo: [Int: Int] = [:]
    func melt(_ g: Int, _ face: Int, _ a: Double, _ noShelter: Bool) -> Int {
        let k = MeltKey(g: g, face: face, a: a, noShelter: noShelter)
        if let m = meltMemo[k] { return m }
        var b = table[g]; b.face = face
        if rules.melt(&b, a, noShelter: noShelter).isEmpty { meltMemo[k] = g; return g }
        b.face = 0
        let idx = store(b)
        meltMemo[k] = idx
        return idx
    }
    func freeze(_ g: Int) -> Int {
        if let m = freezeMemo[g] { return m }
        var b = table[g]
        if rules.freeze(&b).isEmpty { freezeMemo[g] = g; return g }
        let idx = b.grid == table[0].grid ? 0 : store(b)
        freezeMemo[g] = idx
        return idx
    }
    private func store(_ b: Board) -> Int {
        if let i = sig[b.grid] { return i }
        let idx = table.count; table.append(b); sig[b.grid] = idx
        return idx
    }
    /// The board a state sees.
    func world(_ s: FoldState) -> Board { var b = table[s.g]; b.face = s.face; b.her = s.her; return b }
}

/// Brute-force solver: a port of fold-proto/tools/check.js.
/// The hinge is sampled at a few angles; moving between two samples walks the angle in 5° steps,
/// so a character standing on a shadow rides it (or falls) exactly as in the game.
/// Cost = number of angle changes and page turns, priced by FoldTally (0-1 BFS: steps are free) — the game's 折数.
public struct Solver: Sendable {
    public static let angles: [Double] = [0, 90, 100, 110, 120, 125, 130, 140, 150, 180]
    public static let steps15: [Double] = (0...12).map { Double($0 * 15) }

    public let rules: Rules
    public init(_ config: FoldConfig = .standard) { rules = Rules(config) }

    public struct Step: Sendable, Equatable {
        public var posture: Posture; public var angle: Double; public var cell: Cell
        /// 1 once the book has been closed (the board is the stamped one).
        public var st: Int = 0
        /// Which face of the right leaf faces the left page (vol. 2 ch. 6); a step that only changes it is a turn.
        /// Trifold (ch. 12): 2 = the third page on its own crease (`angle` is its angle), 3 = the book with it folded.
        public var face: Int = 0
        /// Where she is, on a level where she answers (vol. 5).
        public var her: Cell? = nil
        /// The grid chain index of this state (check.js keeps it on the path's states; the metrics read it).
        var g: Int = 0
    }
    public struct Solution: Sendable {
        public var cost: Int
        public var steps: [Step]
        /// Cells walked (state transitions that were not hinge moves), as check.js counts `walk`.
        public var walk: Int { steps.count - 1 - cost - (steps.count > 1 && Solver.creaseOnly(steps[steps.count - 2].face, steps[steps.count - 1].face, steps[steps.count - 1].angle) ? 1 : 0) }
    }

    /// The player models check.js `move` opts stand for (vol. 3 ch. 11 「来回」). `noFro`: passes roll only on the sweep of
    /// a close or of the opening after one (the ch. 9/10 player's model). `openPass`: every opening of the closed book rolls,
    /// as if it always went flat (a forced roll at the first 5° step of an opening that stays on the closed side of upright).
    public struct Options: Sendable, Equatable {
        public var noFro = false, openPass = false
        /// Vol. 3 ch. 12: the second crease never moves (check.js `noFlap`, the needsTrifold model).
        public var noFlap = false
        /// Vol. 4 ch. 13: shadows do not protect the ice (check.js `noShelter`, the needsShelter model).
        public var noShelter = false
        /// Vol. 4 ch. 14: on ice a loose stone rolls one square and stops (check.js `noSlide`, the needsSlide model).
        public var noSlide = false
        /// Vol. 5 ch. 17: she never answers, she stands on `G` (check.js `still: true`, the needsReply model).
        public var herStill = false
        /// Vol. 5 ch. 18: a step that would land her on the other page is a wait (check.js `still: 'swap'`, the needsSwap model).
        public var herKeepsPage = false
        /// Vol. 5 ch. 18: the hinge moves only you: no shadow carries her or lets her fall, no stone crushes her (check.js
        /// `noHerRide`, the needsHerRide model). She still stops a loose stone, and the ice still melts under her.
        public var noHerRide = false
        /// Vol. 5 ch. 18: the cranes carry only you (check.js `noHerFly`, the needsHerFly model).
        public var noHerFly = false
        /// Vol. 5 ch. 19: the wax takes you both in one beat (check.js `still: 'meet'`, the needsPass model).
        public var bothAtOnce = false
        public init(noFro: Bool = false, openPass: Bool = false, noFlap: Bool = false, noShelter: Bool = false, noSlide: Bool = false, herStill: Bool = false, herKeepsPage: Bool = false,
                    noHerRide: Bool = false, noHerFly: Bool = false, bothAtOnce: Bool = false) {
            self.noFro = noFro; self.openPass = openPass; self.noFlap = noFlap; self.noShelter = noShelter; self.noSlide = noSlide
            self.herStill = herStill; self.herKeepsPage = herKeepsPage; self.noHerRide = noHerRide; self.noHerFly = noHerFly; self.bothAtOnce = bothAtOnce
        }
    }

    /// The character cell after turning the hinge from a0 to a1 on board `b`, or nil if it falls (or is crushed).
    public func turn(_ b: Board, _ from: Cell, _ a0: Double, _ a1: Double) -> Cell? {
        move(GridChain(b, rules), FoldState(c: from.c, r: from.r, a: a0, face: b.face), a1).map { Cell($0.c, $0.r) }
    }

    /// One hinge move (check.js `move`): the state after turning the hinge from s.a to a, or nil if the figure falls or is
    /// crushed. The angle walks in the game's sub-steps and a figure on a shadow rides it; each time the lifted page passes upright
    /// (vol. 3: the hinge crosses 90°) the loose stones roll first — the rest of the sweep (shadows, the crush when the
    /// book closes) is judged on the rolled board. The book shutting presses the pages after the sweep.
    func move(_ B: GridChain, _ s: FoldState, _ a1: Double, _ opts: Options = Options()) -> FoldState? {
        if case let .to(n) = outcome(B, s, a1, opts) { return n }
        return nil
    }

    /// What one hinge move does (check.js `move`): `.refused` (trifold: a third-page fold that is not allowed here — not a
    /// death), `.dead` (fell or crushed), or the state after it. In the third page's view (face 2) the hinge being turned
    /// is the third page's (flapOf).
    enum Outcome { case refused, dead, to(FoldState) }
    func outcome(_ B: GridChain, _ s: FoldState, _ a1: Double, _ opts: Options = Options()) -> Outcome {
        if s.face == 2 { return flapOf(B, s, a1, opts) }
        return sweep(B, s, a1, opts)
    }

    /// Trifold (vol. 3 ch. 12, check.js flapOf): turning the SECOND crease to b. Only while the book lies flat — from face
    /// 0 (third page flat) or face 3 (folded) at a = 0, or from face 2 (s.a = its angle). The sweep runs in its view (face 2:
    /// right page flat, third page lifted). Reaching flat or folded leaves that view: face 0 / face 3 at a = 0, so a flat
    /// book has one state per third-page posture. A fold over a stone under your feet, or of paper onto you (or, ch. 20, her), is refused (sweep).
    func flapOf(_ B: GridChain, _ s: FoldState, _ b: Double, _ opts: Options = Options()) -> Outcome {
        guard B.base.trifold, !opts.noFlap else { return .refused }
        let b0: Double? = s.face == 2 ? s.a : s.a != 0 ? nil : s.face == 3 ? 180 : 0
        guard let b0 else { return .refused }
        let fm = rules.config.foldMin
        var from = s
        if s.face != 2 {
            let w = B.world(s), f = rules.flapIn(w, Cell(s.c, s.r))
            from = FoldState(c: f.c, r: f.r, a: b0, face: 2, g: s.g, her: s.her.map { rules.flapIn(w, $0) })   // ch. 20: she is read again too
            // taking the third page's crease is enough to meet: you on the wax there, she on the right page's square it is stuck to. No turn: `creaseOnly`
            if rules.isWin(B.world(from), Cell(from.c, from.r), rules.posture(b0)) { return .to(from) }
        }
        if b == b0 { return .refused }
        let o = sweep(B, from, b, opts)
        guard case let .to(n) = o else { return o }
        if b > 0 && b < fm || rules.isWin(B.world(n), Cell(n.c, n.r), rules.posture(n.a)) { return .to(n) }   // won on the way: it goes no further
        guard let out = rules.flapOut(B.world(n), Cell(n.c, n.r), folded: b >= fm) else { return .refused }
        let hers = n.her.flatMap { rules.flapOut(B.world(n), $0, folded: b >= fm) }
        if n.her != nil && hers == nil { return .refused }
        return .to(FoldState(c: out.c, r: out.r, a: 0, face: b >= fm ? 3 : 0, g: n.g, her: hers))
    }

    /// Was only the other crease taken, and nothing turned (check.js creaseOnly)? It costs no fold and no step.
    static func creaseOnly(_ from: Int, _ to: Int, _ a: Double) -> Bool { from != 2 && to == 2 && a == (from == 3 ? 180 : 0) }
    static func creaseOnly(_ s: FoldState, _ n: FoldState) -> Bool { creaseOnly(s.face, n.face, n.a) }

    /// Every third-page move from s that is not already a move() (check.js flaps): from a flat book only, [dead = nil].
    func flaps(_ B: GridChain, _ s: FoldState, _ angles: [Double] = Solver.angles, _ opts: Options = Options()) -> [FoldState?] {
        guard B.base.trifold, s.face != 2, s.a == 0, !opts.noFlap else { return [] }
        var out: [FoldState?] = []
        for b in angles {
            switch flapOf(B, s, b, opts) {
            case .refused: break
            case .dead: out.append(nil)
            case let .to(n): out.append(n)
            }
        }
        return out
    }

    /// One sweep of the hinge in view (check.js `sweep`), in FoldGame.apply's sub-steps and order.
    func sweep(_ B: GridChain, _ s: FoldState, _ a1: Double, _ opts: Options = Options()) -> Outcome {
        var cur = Cell(s.c, s.r), g = s.g, src = s.src, her = s.her, herSrc = s.herSrc
        var b = B.world(s)
        let up = a1 > s.a, fm = rules.config.foldMin
        let wasShut = s.a >= fm   // the shut book holds whoever stands on it (the press may have crushed the ice there) until it opens
        let rolls = !opts.noFro || a1 >= fm || s.a >= fm
        let forced = opts.openPass && s.a >= fm && a1 < fm && !rules.passes(s.a, a1)
        var a0 = s.a
        while a0 != a1 {
            let a = up ? min(a1, a0 + FoldGame.subStep) : max(a1, a0 - FoldGame.subStep)
            // ch. 12: the third page is refused where it would come down, not where it starts: you ride (or fall) until then
            if s.face == 2 && a >= fm && rules.flapRefusal(b, cur) != nil { return .refused }
            if (rolls && rules.passes(a0, a)) || (forced && a0 == s.a) {
                let ng = B.roll(g, s.face, cur, her: her, noSlide: opts.noSlide)
                if ng != g { g = ng; b = B.world(FoldState(c: cur.c, r: cur.r, a: a, face: s.face, g: g, her: her)) }
                src = nil; herSrc = nil
            }
            guard let to = rules.hinged(b, cur, &src, wasShut: wasShut, before: rules.shadows(b, a0), now: rules.shadows(b, a), a) else { return .dead }
            var slid = to != cur
            cur = to
            if let she = her, !opts.noHerRide {   // vol. 5: then she; either death is the level's
                guard let to = rules.hinged(b, she, &herSrc, wasShut: wasShut, before: rules.shadows(b, a0), now: rules.shadows(b, a), a) else { return .dead }
                if to != she { slid = true; her = to; b.her = to }
            }
            if slid && rules.isWin(b, cur, rules.posture(a)) {   // brought there on the way: won, and nothing moves you any more
                return .to(FoldState(c: cur.c, r: cur.r, a: a1, face: s.face, g: g, her: her))
            }
            a0 = a
        }
        let ridden = rides(b, cur, src, a1), herRidden = her.flatMap { rides(b, $0, herSrc, a1) }
        // the press is the shutting: a shut book that moves does not press again. ch. 10: the crane you stand on carries you across, and hers her
        if a1 >= fm && !wasShut { cur = B.carry(g, s.face, cur); if !opts.noHerFly { her = her.map { B.carry(g, s.face, $0) } }; g = B.press(g, s.face) }
        // vol. 4 ch. 13 「冰」: the page came to REST. In the lamp window the lit page's unshadowed ice melts — under your feet,
        // you fall; laid flat, the water freezes back. (A close froze it in the press.) Not in the third page's own view (FoldGame.rest).
        if B.ice && s.face != 2 {
            if rules.lit(a1) {
                g = B.melt(g, s.face, a1, opts.noShelter)
                let w = B.world(FoldState(c: cur.c, r: cur.r, a: a1, face: s.face, g: g))
                if rules.meltedUnder(w, cur) || her.map({ rules.meltedUnder(w, $0) }) == true { return .dead }
            } else if a1 == 0 { g = B.freeze(g) }
        }
        return .to(FoldState(c: cur.c, r: cur.r, a: a1, face: s.face, g: g, src: ridden, her: her, herSrc: herRidden))
    }

    /// One step onto the neighbouring cell `n`, and her answer to it (check.js stepTo). `b` = world(s), `sh` its shadows at s.a.
    func stepped(_ b: Board, _ s: FoldState, to n: Cell, _ sh: [Cell: Int], _ opts: Options = Options()) -> FoldState {
        var t = s
        t.c = n.c; t.r = n.r; t.src = nil
        guard let her = s.her, !opts.herStill, let to = rules.echo(b, from: Cell(s.c, s.r), to: n, rules.posture(s.a), sh),
              !opts.herKeepsPage || rules.isRight(to.c) == rules.isRight(her.c) else { return t }
        t.her = to; t.herSrc = nil
        return t
    }

    /// `src` as a state says it (check.js rideOf): nil where it does not matter, or where a fresh look at the square finds the same one.
    func rides(_ b: Board, _ cur: Cell, _ src: Int?, _ a: Double) -> Int? {
        guard let src, !b[cur].isFloor, b[cur] != .gate, rules.shadows(b, a)[cur] != src else { return nil }
        return src
    }

    /// The level's grid chain (check.js grids), or nil for a bad map.
    func chain(_ level: Level) -> GridChain? {
        guard let base = try? Board(level: level, columnsPerPage: rules.n) else { return nil }
        return GridChain(base, rules)
    }
    func startOf(_ B: GridChain) -> FoldState { FoldState(c: B.base.start.c, r: B.base.start.r, a: 0, face: 0, g: 0, her: B.base.her) }

    /// Turning the closed book over (check.js flipOf): `.notAllowed` (open, on the leaf, no third page), `.crushed` (a
    /// stone on the new facing page over the figure, or over her), or the state after it.
    enum Flip { case notAllowed, crushed, to(FoldState) }
    func flipOf(_ B: GridChain, _ s: FoldState) -> Flip {
        let w = B.world(s), here = Cell(s.c, s.r)
        if rules.flipBlock(w, here, s.a) != nil { return .notAllowed }
        var turned = w; turned.face ^= 1
        if rules.crushed(turned, here, s.a) || s.her.map({ rules.crushed(turned, $0, s.a) }) == true { return .crushed }
        let to = B.carry(s.g, s.face ^ 1, here)   // a crane under your feet flies to the page you turned to, with you; hers with her
        return .to(FoldState(c: to.c, r: to.r, a: s.a, face: s.face ^ 1, g: B.press(s.g, s.face ^ 1), her: s.her.map { B.carry(s.g, s.face ^ 1, $0) }))
    }
    func step(_ s: FoldState) -> Step { Step(posture: rules.posture(s.a), angle: s.a, cell: Cell(s.c, s.r), st: s.st, face: s.face, her: s.her, g: s.g) }

    public func solve(_ level: Level, angles: [Double] = Solver.angles) -> Solution? { solve(level, angles: angles, from: nil) }
    public func solve(_ level: Level, angles: [Double] = Solver.angles, options: Options) -> Solution? { solve(level, angles: angles, from: nil, options: options) }

    /// 0-1 BFS from `from` (default: the level's start, flat, unpressed): angle changes and page turns cost 1, steps 0.
    /// A `from` state's g indexes `chain`, so pass that chain when starting mid-game.
    func solve(_ level: Level, angles: [Double] = Solver.angles, from: FoldState?, chain: GridChain? = nil, noFlip: Bool = false, options: Options = Options()) -> Solution? {
        guard let B = chain ?? self.chain(level) else { return nil }
        let start = from ?? startOf(B)
        var parent: [FoldState: FoldState] = [:]
        var dist: [FoldState: Int] = [start: 0]
        // deque: `front` is a stack (unshift), `back` a queue (push)
        var front: [(FoldState, Int)] = [], back: [(FoldState, Int)] = [(start, 0)], head = 0
        while !front.isEmpty || head < back.count {
            let (s, cost): (FoldState, Int)
            if let f = front.popLast() { (s, cost) = f } else { (s, cost) = back[head]; head += 1 }
            if cost > dist[s]! { continue }
            let p = rules.posture(s.a)
            let b = B.world(s)
            let here = Cell(s.c, s.r)
            if rules.isWin(b, here, p) {
                var chain: [FoldState] = [s], k = s
                while let up = parent[k] { chain.insert(up, at: 0); k = up }
                return Solution(cost: cost, steps: chain.map(step))
            }
            var next: [(FoldState, Int)] = []
            for a in angles where FoldTally.cost(from: s.a, to: a) > 0 {
                if let n = move(B, s, a, options) { next.append((n, FoldTally.cost(from: s.a, to: a))) }
            }
            if !noFlip, case let .to(f) = flipOf(B, s) { next.append((f, FoldTally.turnCost)) }
            for case let f? in flaps(B, s, angles, options) { next.append((f, Self.creaseOnly(s, f) ? 0 : 1)) }   // trifold: the second crease
            let sh = rules.shadows(b, s.a)
            for nb in rules.neighbours(b, here, p, sh, bothAtOnce: options.bothAtOnce) { next.append((stepped(b, s, to: nb, sh, options), 0)) }
            for (nState, w) in next {
                if let d = dist[nState], d <= cost + w { continue }
                dist[nState] = cost + w; parent[nState] = s
                if w > 0 { back.append((nState, cost + w)) } else { front.append((nState, cost)) }
            }
        }
        return nil
    }

    /// The shortest solution as tools/gen.js `bestPath` measures it: fewest posture changes (a page turn is one), then
    /// fewest steps (cost 1000 · hinge + 1 · step). `len` = par + steps is the v3 length the tiers gate.
    public func shortest(_ level: Level, angles: [Double] = Solver.angles, options: Options = Options()) -> (par: Int, steps: Int, path: [Step])? {
        guard let B = chain(level) else { return nil }
        return shortest(B, from: startOf(B), angles: angles, options: options)
    }
    /// The same from any state of `B`.
    private func shortest(_ B: GridChain, from start: FoldState, angles: [Double], options: Options = Options(), stop: () -> Bool = { false }) -> (par: Int, steps: Int, path: [Step])? {
        var dist: [FoldState: Int] = [start: 0], parent: [FoldState: FoldState] = [:], open = Heap(), popped = 0
        open.push(0, start)
        while let (cost, s) = open.pop() {
            popped += 1
            if popped % 64 == 0, stop() { return nil }
            if cost > dist[s]! { continue }
            let b = B.world(s), here = Cell(s.c, s.r), p = rules.posture(s.a)
            if rules.isWin(b, here, p) {
                var chain = [s], k = s
                while let up = parent[k] { chain.insert(up, at: 0); k = up }
                return (cost / 1000, cost % 1000, chain.map(step))
            }
            var next: [(FoldState, Int)] = []
            for a in angles where FoldTally.cost(from: s.a, to: a) > 0 {
                if let n = move(B, s, a, options) { next.append((n, 1000 * FoldTally.cost(from: s.a, to: a))) }
            }
            if case let .to(f) = flipOf(B, s) { next.append((f, 1000 * FoldTally.turnCost)) }
            for case let f? in flaps(B, s, angles, options) { next.append((f, Self.creaseOnly(s, f) ? 0 : 1000)) }   // trifold: the second crease (gen.js explore)
            let sh = rules.shadows(b, s.a)
            for nb in rules.neighbours(b, here, p, sh, bothAtOnce: options.bothAtOnce) { next.append((stepped(b, s, to: nb, sh, options), 1)) }
            for (n, w) in next {
                if let d = dist[n], d <= cost + w { continue }
                dist[n] = cost + w; parent[n] = s; open.push(cost + w, n)
            }
        }
        return nil
    }

    /// gen.js bestPath's binary heap, sift for sift: among equally short solutions both sides must find the same one.
    private struct Heap {
        private var a: [(cost: Int, s: FoldState)] = []
        mutating func push(_ cost: Int, _ s: FoldState) {
            a.append((cost, s))
            var i = a.count - 1
            while i > 0, case let p = (i - 1) / 2, a[p].cost > a[i].cost { a.swapAt(p, i); i = p }
        }
        mutating func pop() -> (Int, FoldState)? {
            guard let top = a.first, let last = a.popLast() else { return nil }
            if a.isEmpty { return top }
            a[0] = last
            var i = 0
            while true {
                let l = 2 * i + 1, r = l + 1
                var m = i
                if l < a.count, a[l].cost < a[m].cost { m = l }
                if r < a.count, a[r].cost < a[m].cost { m = r }
                if m == i { return top }
                a.swapAt(m, i); i = m
            }
        }
    }

    /// gen.js measure (ch. 11): `passes` = hinge moves of the shortest solution that take the lifted page through upright;
    /// `fros` = leans that come back — two consecutive hinge moves that both pass, no end closed, no turn between (a pair is spent).
    public func passesAndFros(_ level: Level) -> (passes: Int, fros: Int)? {
        guard let path = shortest(level)?.path else { return nil }
        var hinge: [Int] = []
        for i in 1..<max(1, path.count) where path[i].face == path[i - 1].face && path[i].angle != path[i - 1].angle { hinge.append(i) }
        let isPass = { (i: Int) in rules.passes(path[i - 1].angle, path[i].angle) }
        let shut = { (i: Int) in path[i].posture == .closed }
        var fros = 0, k = 0
        while k + 1 < hinge.count {
            let i = hinge[k], j = hinge[k + 1]
            if isPass(i) && isPass(j) && !shut(i - 1) && !shut(i) && !shut(j) && !(i + 1..<j + 1).contains(where: { path[$0].face != path[$0 - 1].face && $0 < j }) { fros += 1; k += 2 } else { k += 1 }
        }
        return (hinge.filter(isPass).count, fros)
    }

    /// Can the goal still be reached from here (the game's dead-end check, design-review-v2c1 §3)? `closedOnce`: the
    /// first close has happened (the board in play is the stamped one). `riding`: whose shadow carries the figure now, if any.
    /// `her`, `herRiding`: the same for her, on a level where she answers (without `her` she stands where she began).
    public func canStillWin(_ level: Level, from cell: Cell, angle: Double, closedOnce: Bool, riding src: Int? = nil, her: Cell? = nil, herRiding: Int? = nil) -> Bool {
        guard let B = chain(level) else { return false }
        return solve(level, angles: Solver.angles, from: FoldState(c: cell.c, r: cell.r, a: angle, face: 0, g: closedOnce ? B.press(0, 0) : 0, src: src, her: her ?? B.base.her, herSrc: herRiding), chain: B) != nil
    }

    /// The same, from a live board (vol. 2 ch. 6: after turns the grid is not just "stamped once"). The chain is seeded
    /// with the board as it is now; `closedOnce` keeps g > 0 semantics (a pressed board) for the metrics' sake. She
    /// stands where `board` has her.
    public func canStillWin(_ level: Level, board: Board, from cell: Cell, angle: Double, riding src: Int? = nil, herRiding: Int? = nil) -> Bool {
        let (B, start) = live(board, from: cell, angle: angle, riding: src, herRiding: herRiding)
        return solve(level, angles: Solver.angles, from: start, chain: B) != nil
    }

    /// The shortest way to win from a live board, or nil if there is none (the 「?」 of the levels where she answers). `stop`: nobody waits for
    /// the answer any more; what comes back then means nothing.
    public func route(board: Board, from cell: Cell, angle: Double, riding src: Int? = nil, herRiding: Int? = nil, angles: [Double] = Solver.angles, stop: () -> Bool = { false }) -> [Step]? {
        let (B, start) = live(board, from: cell, angle: angle, riding: src, herRiding: herRiding)
        return shortest(B, from: start, angles: angles, stop: stop)?.path
    }

    /// A live board as a chain of its own and the state on it.
    private func live(_ board: Board, from cell: Cell, angle: Double, riding src: Int?, herRiding: Int?) -> (GridChain, FoldState) {
        var b = board; var face = b.face, cell = cell, angle = angle
        // trifold: the third page's view laid flat or folded is the book's flat state (the solver's canonical face 0 / 3)
        if b.trifold && face == 2 && (angle <= 0.5 || angle >= rules.config.foldMin) {
            let folded = angle >= rules.config.foldMin
            let hers = b.her.flatMap { rules.flapOut(b, $0, folded: folded) }
            if let out = rules.flapOut(b, cell, folded: folded), b.her == nil || hers != nil { cell = out; b.her = hers; face = folded ? 3 : 0; angle = 0 }
        }
        b.face = 0
        return (GridChain(b, rules), FoldState(c: cell.c, r: cell.r, a: angle, face: face, g: 0, src: src, her: b.her, herSrc: herRiding))
    }

    /// Does a route found under another player's model (its steps) survive on the real board (check.js `survives`)? Hinge
    /// moves are replayed with move() / flipOf() / flapOf(), steps must still be neighbours, and the end must still win.
    /// Vol. 4 ch. 13: the "ice is paper" route steps onto water, or the rest it ends on melts the ice under its feet.
    public func survives(_ level: Level, _ path: [Step]) -> Bool {
        guard let B = chain(level), !path.isEmpty else { return false }
        var cur = startOf(B)
        for i in 1..<path.count {
            let p = path[i - 1], n = path[i]
            if n.angle != p.angle || n.face != p.face {
                var next: FoldState?
                if n.face != p.face && n.angle == p.angle && (n.face == 1 || p.face == 1) {
                    if case let .to(f) = flipOf(B, cur) { next = f }
                } else if p.face == 2 || n.face == 2 || n.face != p.face {
                    if case let .to(f) = flapOf(B, cur, n.face == 2 ? n.angle : n.face == 3 ? 180 : 0) { next = f }
                } else { next = move(B, cur, n.angle) }
                guard let next else { return false }
                cur = next
            } else {
                let w = B.world(cur)
                let sh = rules.shadows(w, cur.a)
                guard rules.neighbours(w, Cell(cur.c, cur.r), rules.posture(cur.a), sh).contains(n.cell) else { return false }
                cur = stepped(w, cur, to: n.cell, sh)
            }
        }
        return rules.isWin(B.world(cur), Cell(cur.c, cur.r), rules.posture(cur.a))
    }

    /// Everything check.js reports about a level, in the same shape as levels.json `expect`.
    public func report(_ level: Level, withDifficulty: Bool = true) -> Expectation {
        let cfg = rules.config
        let shade = Solver.angles.filter { $0 >= cfg.shadeMin && $0 < cfg.foldMin }
        let full = solve(level)
        let noFold = solve(level, angles: Solver.angles.filter { $0 < cfg.foldMin })
        let noPop = solve(level, angles: Solver.angles.filter { $0 < cfg.popMin || $0 > cfg.popMax })
        let all = level.map.joined()
        func without(_ ch: Character, as other: Character = ".") -> Solution? {
            var l = level
            l.map = level.map.map { String($0.map { $0 == ch ? other : $0 }) }   // like JS row.split(ch).join('.'): every occurrence
            return solve(l)
        }
        /// A reader with another model of the rules finds no route, a dearer one, or one that fails on the real board.
        func misled(_ s: Solution?) -> Bool {
            guard let s else { return true }
            return full.map { s.cost > $0.cost } == true || !survives(level, s.steps)
        }
        var e = Expectation(solvable: full != nil, changes: full?.cost, needsFold: noFold == nil, needsPop: noPop == nil,
                            stepped15: solve(level, angles: Solver.steps15) != nil)
        func stoneIn(_ x: Substring) -> Bool { x.contains("x") || x.contains("r") }
        if stoneIn(Substring(all)) && (level.map.contains(where: { stoneIn($0.dropFirst(rules.n)) }) || all.contains("g") || (level.lamp ?? "").contains("L")) {
            e.needsShade = solve(level, angles: Solver.angles.filter { !shade.contains($0) }) == nil
            let oneShade = shade.contains { keep in solve(level, angles: Solver.angles.filter { !shade.contains($0) || $0 == keep }) != nil }
            e.needsRide = !oneShade
        }
        if let lamp = level.lamp, lamp != "R" { var r = level; r.lamp = "R"; e.needsLamp = solve(r) == nil }   // the lamp back on the right bank
        if all.contains("r") {   // vol. 3 ch. 9: unsolvable with the loose stones glued down
            e.needsRoll = without("r", as: "x") == nil
        }
        if all.contains("r") {   // vol. 3 ch. 11: unsolvable, or dearer, without a lean that comes back / a re-close from a lean
            let nf = solve(level, options: Options(noFro: true)), nh = solve(level, options: Options(openPass: true))
            e.needsFro = nf == nil || (full != nil && nf!.cost > full!.cost)
            e.needsHover = nh == nil || (full != nil && nh!.cost > full!.cost)
        }
        if all.contains("h") { e.needsCrane = without("h") == nil }   // vol. 3 ch. 10: the cranes unfolded into plain paper
        if all.contains("A") { e.needsGate = without("A") == nil }   // the angle gate laid down as paper
        if all.contains("k") { e.needsKey = without("k") == nil }
        if all.contains("i") { e.needsInk = without("i") == nil }
        if all.contains("I") { e.needsWet = without("I") == nil }   // the wet ink dried into plain paper
        if all.contains("g") {
            e.needsGlue = without("g") == nil
            if var b = try? Board(level: level, columnsPerPage: rules.n) { e.glueFires = rules.stamp(&b).contains { $0.kind == .glue } }
        }
        if all.contains("~") {   // vol. 4 ch. 13 「冰」
            e.needsIce = misled(without("~"))   // the ice as paper that never melts (the player who has not read it)
            let ns = solve(level, options: Options(noShelter: true))   // shadows do not protect the ice
            e.needsShelter = ns == nil || (full != nil && ns!.cost > full!.cost)
            if all.contains("r") {   // vol. 4 ch. 14 「滑」: the ch. 9 reader (a stone on ice rolls one square and stops)
                e.needsSlide = misled(solve(level, options: Options(noSlide: true)))
            }
        }
        if level.thaw == true {   // vol. 4 ch. 16 「融」: the ch. 13 reader — water freezes back when the book lies flat or closes
            var l = level; l.thaw = nil
            e.needsThaw = misled(solve(l))
        }
        if level.isReply {   // vol. 5 ch. 17 「应」
            e.needsReply = misled(solve(level, options: Options(herStill: true)))
            let path = full?.steps ?? []
            e.waits = zip(path, path.dropFirst()).filter { $0.angle == $1.angle && $0.face == $1.face && $0.cell != $1.cell && $0.her == $1.her }.count
            e.needsWait = e.waits! >= 1
            // ch. 18 「渡」
            if (level.lamp ?? "").contains("L") || all.contains("r") { e.needsHerRide = misled(solve(level, options: Options(noHerRide: true))) }
            if all.contains("h") { e.needsHerFly = misled(solve(level, options: Options(noHerFly: true))) }
            e.needsSwap = misled(solve(level, options: Options(herKeepsPage: true)))
            // ch. 19 「封」: the ch. 18 reader, for whom the wax takes you both in one beat. His route may cost as many folds as the real one and
            // only save steps, so it is `shortest` that finds it, as gen.js does and the prototype's gate reads (plan-1.2.md D6)
            if all.contains("s") {
                let both = shortest(level, options: Options(bothAtOnce: true)), real = shortest(level)
                e.needsPass = both.map { m in real.map { m.par > $0.par } == true || !survives(level, m.path) } ?? true
            }
        }
        if all.contains("s") { e.needsSeal = misled(without("s")) }   // vol. 5 ch. 19 「封」: the wax as paper that never sticks
        if all.contains("m") {   // vol. 4 ch. 15 「镜」: the mirror read as a plain stone (its shadow lands and stops)
            e.needsMirror = misled(without("m", as: "x"))
        }
        if level.isTrifold { e.needsTrifold = solve(level, options: Options(noFlap: true)) == nil }   // vol. 3 ch. 12: without the second crease
        else if (level.map.first?.count ?? 0) > 2 * rules.n { e.needsFlip = solve(level, angles: Solver.angles, from: nil, noFlip: true) == nil }
        if withDifficulty, full != nil { e.difficulty = Difficulty(self).analyse(level)?.summary }
        return e
    }
}
