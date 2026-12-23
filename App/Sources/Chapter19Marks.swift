import SwiftUI
import FoldCore

// Ch. 19 「封」 (fold-proto design-ch19.md; docs/plan-1.2.md §4.3): wax is paper until the book first shuts; then it and the square facing it
// are one square for good. FoldCore decides all of that (`Rules.sealedAt`, `bridge`, `together`); this file is what it looks and feels like.

// MARK: - what the model remembers of it

struct WaxNews {
    /// Both halves of what the last press sealed, from the press until the seal is down on them: nothing shows there before.
    var due: Set<Cell> = []
    /// The press is over but the seal has not started: what to say with it, and not before when. It waits for the page (`startSeal`).
    var waiting: (words: String, from: Date, press: Date)?
    /// What it sealed, for as long as the caption may be up: a move taken back that was not the press leaves all of it alone.
    var cells: Set<Cell> = []
    /// When the seal started to come down on them.
    var pressed: [Cell: Date] = [:]
    /// How many seals have come down since the last undo, for the tests; the caption of the last, to take it away again.
    var beats = 0, caption: String?
    /// A stone was sealed and no gap has been without its shadow yet; then, when one is: it is still there for a moment, and goes.
    var shadeOwed = false, shadeFrom: Date?
    /// The wax would have taken you both: the half each of you leant towards, and how far you lean (0 … 1).
    var refused: (yours: Cell, hers: Cell)?
    var lean = 0.0
}

extension GameModel {
    /// The seal: down in 180 ms, settled in 90, as every seal in the book. The old shadow: seen for 250 ms, gone in 300.
    static let sealDown = 0.18, sealSettle = 0.09, shadeHold = 0.25, shadeFade = 0.3
    /// The seal starts as the page comes to lie on the other (the press itself is at foldMin, the paper still in the air), or, if it turns
    /// back before that, on the two open squares. Or where the page comes to rest between the two (a button's 15° step, a finger that let go).
    static let sealFrom = 172.0, sealBack = 150.0
    /// `sealed` stays this long, whatever is to be said next.
    static let sealCaption = 1.8

    // MARK: the press that seals

    /// `later`: the same press printed, glued or opened something. The wax comes last then, on screen as in the rules.
    func noteSealed(_ cells: [Cell], later: Bool) {
        guard cells.count == 2 else { return }
        if wax.waiting == nil && wax.due.isEmpty { wax.cells = [] }
        wax.due.formUnion(cells); wax.cells.formUnion(cells)
        if cells.contains(where: { game.board[$0].isOpaque }) { wax.shadeOwed = true }
        if wax.waiting == nil { wax.waiting = (sealedWords(cells), .now.addingTimeInterval(later && !settings.motionReduced ? 0.36 : 0), .now) }   // several drops, one beat
    }
    /// After every move of the hinge, and once the page rests (`rested`): it will not come any nearer then.
    func startSeal(rested: Bool = false) {
        guard let next = wax.waiting, rested || angle >= Self.sealFrom || angle < Self.sealBack else { return }
        wax.waiting = nil
        let rm = settings.motionReduced, start = max(Date.now, next.from)
        for c in wax.due { wax.pressed[c] = start }
        waxTask?.cancel()
        waxTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self else { return }
            if !self.won { self.wax.caption = next.words; self.show(next.words, speak: false, hold: Self.sealCaption, since: next.press) }
            try? await Task.sleep(for: .seconds(rm ? 0 : Self.sealDown))
            guard !Task.isCancelled else { return }
            self.haptics.seal(); self.sound.seal()
            self.wax.beats += 1
            withAnimation(.easeOut(duration: 0.15)) { self.wax.due = [] }
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self.wax.pressed = [:] }
        }
    }
    /// A death: why comes at once, before anything still to be said of a seal, and nothing of it comes after.
    func dropSealWords() {
        guard wax.waiting != nil || !wax.due.isEmpty else { return }
        wax.waiting = nil
        waxTask?.cancel()
    }
    func sealedWords(_ cells: [Cell]) -> String {
        let cols = cells.map { L10n.t("col", ["c": mapCol($0.c, $0.r) + 1]) }   // ch. 20: the third page's own column
        return L10n.t("sealed", ["a": cols[0], "b": cols[1]])
    }

    // MARK: a sealed stone has no shadow

    /// The first time since a stone was sealed that a gap lies in the lamp without the shadow it would have had: it is shown once more, going.
    func noteSealedShade() {
        guard wax.shadeOwed, rules.lit(angle) else { return }
        let was = softShade()
        guard was.keys.contains(where: { lostShade($0, was) }) else { return }
        wax.shadeOwed = false; wax.shadeFrom = .now
        waxShadeTask?.cancel()
        waxShadeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.shadeHold + Self.shadeFade))
            if !Task.isCancelled { self?.wax.shadeFrom = nil }
        }
    }
    /// The gap `c` was a sealed stone's to shade.
    func sealedShade(_ c: Cell) -> Bool { wax.shadeFrom != nil && lostShade(c, softShade()) }
    /// The shadows as they would be with the wax still soft: the engine's own.
    private func softShade() -> [Cell: Int] {
        var soft = board
        for r in 0..<soft.h { for q in 0..<soft.w where soft[q, r].isSeal { soft[q, r] = .wax } }
        return rules.shadows(soft, angle)
    }
    private func lostShade(_ c: Cell, _ was: [Cell: Int]) -> Bool {
        guard shade[c] == nil, isGap(c), let from = was[c], from >= 0 else { return false }
        return rules.sealedAt(board, Cell(from, c.r))
    }

    // MARK: 「别两个人一起进来」

    /// The step is refused and nobody moved: each of you leans half a square towards the wax and comes back.
    func refusedAtWax(yours: Cell, hers: Cell) {
        haptics.nope()
        if settings.soundMode { sound.hollow(pan: pan(of: yours)) }
        if let her { herTurns(from: her, toward: hers) }
        let rm = settings.motionReduced
        countNope()
        wax.refused = (yours, hers); wax.lean = 0
        withAnimation(rm ? .linear(duration: 0.1) : .easeOut(duration: 0.11)) { wax.lean = 1 }
        waxLeanTask?.cancel()
        waxLeanTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }
            withAnimation(rm ? .linear(duration: 0.1) : .spring(response: 0.28, dampingFraction: 0.5)) { self?.wax.lean = 0 }
            try? await Task.sleep(for: .milliseconds(400))
            if !Task.isCancelled { self?.wax.refused = nil }
        }
    }
    /// A step onto the wax next to you that it would not take: felt, seen and said. false: that is not why.
    func refusedStep(to c: Cell) -> Bool {
        guard let hers = refusal(c) else { return false }
        refusedAtWax(yours: c, hers: hers)
        show(L10n.t("no.together"))
        return true
    }
    /// Her half, if a step onto `c` beside you is one the wax would not take.
    private func refusal(_ c: Cell) -> Cell? { abs(c.c - char.c) + abs(c.r - char.r) == 1 ? rules.together(board, char, c, posture, shade) : nil }
    /// A touch where two pages overlap on screen is meant for this square: you can go there, or are told why the wax will not have you.
    func answersTap(_ c: Cell) -> Bool { canReach(c) || refusal(c) != nil }
    /// Where one of you is drawn, `at` giving the squares' places; Reduce Motion: nobody moves, you both dim (`refusedDim`).
    func leant(_ c: Cell, you: Bool, _ at: (Cell) -> CGPoint) -> CGPoint {
        let a = at(c)
        guard let to = wax.refused, !settings.motionReduced else { return a }
        let b = at(you ? to.yours : to.hers)
        return CGPoint(x: a.x + (b.x - a.x) * 0.5 * wax.lean, y: a.y + (b.y - a.y) * 0.5 * wax.lean)
    }
    var refusedDim: Double { settings.motionReduced && wax.refused != nil ? 1 - 0.55 * wax.lean : 1 }

    // MARK: the way across

    /// Standing on `c` you could step over the wax: the engine's own answer, whoever may be in your way at the moment (a refused step does
    /// not take the way across off the page).
    func crossesFrom(_ c: Cell) -> Bool {
        var ground = board
        ground.her = nil
        return posture == .closed ? rules.crossesSeal(ground, c, .open, [:]) : rules.crossesSeal(ground, c, posture, shade)
    }
    /// The book has a sealed pair to cross from the page below, so the lifted page can be walked onto while it leans.
    var waxLeadsUp: Bool { level.isReply && hasWax && (0..<board.h).contains { r in (0..<config.columnsPerPage).contains { crossesFrom(Cell($0, r)) } } }

    func crossesWax(_ a: Cell, _ b: Cell) -> Bool { a.r == b.r && b.c == rules.mirror(a.c) && rules.sealedAt(board, a) }
    /// A route in the runs the eye can follow: broken where it goes over the wax, at each half's edge towards the crease.
    func waxRuns(_ route: [Cell]) -> [[(cell: Cell, edge: Bool)]] {
        var runs: [[(cell: Cell, edge: Bool)]] = [[]]
        for c in route {
            if let last = runs[runs.count - 1].last?.cell, crossesWax(last, c) {
                runs[runs.count - 1].append((last, true)); runs.append([(c, true)])
            }
            runs[runs.count - 1].append((c, false))
        }
        return runs
    }

    /// What VoiceOver adds to a square with wax on it or facing it.
    func sealWords(_ s: CellFacts.Seal?, at c: Cell) -> String? {
        // `col` is a column in view; a trifold's squares are called by the letter's own (ch. 20)
        func col(_ v: Int) -> String { L10n.t("col", ["c": mapCol(v - 1, c.r) + 1]) }
        return switch s {
        case .willStick(let v): L10n.t("seal.will", ["col": col(v)])
        case .stuck(let v, crosses: true): L10n.t("seal.crosses", ["col": col(v)])
        case .stuck(let v, _): L10n.t("seal.stuck", ["col": col(v)])
        case nil: nil
        }
    }

    /// A new level, a restart, an undo, a drag called off, a death: nothing of the wax is still under way, nor is it said to be sealed.
    /// `back`: one move was taken back; if the wax is still sealed after it, its seal comes down and its caption stays.
    func clearWax(back: Bool = false) {
        waxShadeTask?.cancel(); waxLeanTask?.cancel()
        if back && !wax.cells.isEmpty && wax.cells.allSatisfy({ rules.sealedAt(board, $0) }) {
            wax.refused = nil; wax.lean = 0; wax.shadeFrom = nil
            startSeal(rested: true)
            return
        }
        waxTask?.cancel()
        if let said = wax.caption { dropToast(said) }
        wax = WaxNews()
    }
}

// MARK: - the drop

/// Sealing wax (§4.3): a round drop in the seals' red, 0.44 of the square, a small square print in its middle. Glue is a teardrop in amber:
/// neither shape nor colour is shared. High contrast: a black ring, the square inside it. (`WaxDrop` is the chapter opener's, a drop alone.)
/// On a trifold (ch. 20) sealed wax can be off the square it is stuck to, or lie right on it, the third page folded in: ringed all the same, and no bridge, not even
/// part of one. A bridge is where you can step across now.
struct WaxTile: View {
    let size: Double
    var seal: Rules.SealView?
    @Environment(\.highContrast) private var hc

    var body: some View {
        let d = size * 0.44
        ZStack {
            if seal == .apart || seal == .below { WaxRingMark(size: size, open: seal == .apart) }
            if hc {
                Circle().fill(Tok.hcPaper).frame(width: d, height: d)
                Circle().strokeBorder(Tok.hcInk, lineWidth: 3).frame(width: d, height: d)
                Rectangle().strokeBorder(Tok.hcInk, lineWidth: 2).frame(width: d * 0.4, height: d * 0.4)
            } else {
                WaxBlob().fill(Tok.sealMuted).frame(width: d, height: d)
                    .shadow(color: .black.opacity(0.22), radius: size * 0.02, y: size * 0.015)
                // the seal's rim, pressed in: lit below, dark above
                Circle().stroke(LinearGradient(colors: [.black.opacity(0.26), .white.opacity(0.34)], startPoint: .top, endPoint: .bottom), lineWidth: max(0.8, size * 0.02))
                    .frame(width: d * 0.74, height: d * 0.74)
                RoundedRectangle(cornerRadius: size * 0.01).strokeBorder(Tok.paperNew.opacity(0.92), lineWidth: max(1, size * 0.026)).frame(width: d * 0.38, height: d * 0.38)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Not quite a circle: wax that ran a little before it set.
nonisolated struct WaxBlob: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        for k in 0..<72 {
            let a = Double(k) / 72 * 2 * .pi, d = 0.5 * (0.96 + 0.03 * sin(3 * a + 0.6) + 0.02 * sin(5 * a + 2))
            let q = CGPoint(x: r.midX + cos(a) * d * r.width, y: r.midY + sin(a) * d * r.height)
            if k == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - the pair, with the book open

/// What an open page shows of a sealed pair (§4.3). A ring round the drop: it is sealed. On the square facing it, when that is no ground, what
/// it is stuck to: a spot of wax on the stone, a dashed ring in a gap. A bridge, from either half to the crease: here you can step across.
enum WaxMark: String { case ring = "r", stone = "s", gap = "g", bridge = "b" }

extension GameModel {
    func waxMarks(_ c: Cell) -> [WaxMark] {
        guard rules.sealedAt(board, c), !wax.due.contains(c) || wax.pressed[c] != nil else { return [] }
        let drop = rules.sealed(board, c), down = !wax.due.contains(c)
        var out: [WaxMark] = drop ? [.ring] : []
        guard down else { return out }
        if crossesFrom(c) { out.append(.bridge) }
        else if !drop { if board[c].isBlock { out.append(.stone) } else if !board[c].isFloor { out.append(.gap) } }
        return out
    }
    /// For the tests: every square's, e.g. "2,0rb 5,0b" (ch. 20: "11,0p", the square a seal is apart from).
    var waxProbe: String {
        guard hasWax else { return "" }
        let n = config.columnsPerPage, all = (0..<board.h).flatMap { r in (0..<2 * n).map { Cell($0, r) } }
        let pairs = all.compactMap { c in
            let m = waxMarks(c).map(\.rawValue).joined()
            return m.isEmpty ? nil : "\(c.c),\(c.r)\(m)"
        }
        // ch. 20: the other half of a seal that is apart
        let parted = !board.trifold ? [] : (0..<board.h).flatMap { r in (board.face == 2 ? -n..<2 * n : 0..<(board.face == 0 ? 3 : 2) * n).map { Cell($0, r) } }.filter(partedFromSeal)
        return (pairs + parted.map { "\($0.c),\($0.r)p" }).joined(separator: " ")
    }
}

/// These marks on an open page. `back`: the lifted page seen from behind, laid out on the page under it and faint, as glue is through the
/// lit sheet; nothing is drawn round its gaps then.
struct WaxLayer: View {
    let model: GameModel
    let geo: BookGeometry
    let page: Spread.Page
    var back = false
    /// The drops too: `LiftedSquares` draws no objects.
    var drops = false
    /// Ch. 20: a third sheet lying beside the two that face each other, square by square. No wax holds on it; its drops are drawn here so that they
    /// do not pale with the sheet.
    var beside: [(cell: Cell, slot: CGPoint)] = []
    @Environment(\.highContrast) private var hc
    @Environment(\.skin) private var skin

    var body: some View {
        let rules = model.rules, board = model.board, n = model.config.columnsPerPage
        let all = !model.hasWax || !beside.isEmpty ? [] : (0..<board.h).flatMap { r in (page == .fixed ? 0..<n : n..<2 * n).map { Cell($0, r) } }
        ZStack(alignment: .topLeading) {
            if drops {
                ForEach(all.filter { board[$0] == .wax || board[$0].isSeal }, id: \.self) { c in
                    WaxTile(size: geo.tile, seal: model.sealView(c)).position(geo.center(Cell(rules.mirror(c.c), c.r)))
                }
            }
            ForEach(all.filter { rules.sealedAt(board, $0) }, id: \.self) { c in
                let at = geo.center(back ? Cell(rules.mirror(c.c), c.r) : c), marks = model.waxMarks(c)
                if marks.contains(.bridge) { half(at, fromDrop: rules.sealed(board, c)) }
                if marks.contains(.stone) { spot(board[c].isOpaque).position(at) }
                if marks.contains(.gap) && !back { inGap.position(at) }
                if marks.contains(.ring) || model.wax.pressed[c] != nil {
                    WaxRing(model: model, cell: c, size: geo.tile, stays: rules.sealed(board, c), open: true).position(at)
                }
            }
            // ch. 20: the square a seal is stuck to, the two of them apart
            ForEach(all.filter(model.partedFromSeal), id: \.self) { c in parted(c).position(geo.center(back ? Cell(rules.mirror(c.c), c.r) : c)) }
            if model.hasWax {
                ForEach(beside, id: \.cell) { x in
                    if model.shownTile(x.cell).isSeal { WaxTile(size: geo.tile, seal: .apart).position(x.slot) }
                    if model.partedFromSeal(x.cell) { parted(x.cell).position(x.slot) }
                }
            }
        }
        .opacity(back && !hc ? 0.75 : 1)
        .frame(width: geo.pageSize.width, height: geo.pageSize.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// The drop's own ring, empty; on what is no ground, the marks it has there when the two face each other.
    @ViewBuilder private func parted(_ c: Cell) -> some View {
        let t = model.shownTile(c)
        if t.isBlock { spot(t.isOpaque) } else if t.isFloor { WaxRingMark(size: geo.tile, open: true) } else if !back { inGap }
    }
    @ViewBuilder private func half(_ at: CGPoint, fromDrop: Bool) -> some View {
        let edge = creaseEdge(geo, at, fixed: page == .fixed || back), a = fromDrop ? 0.66 : 0.0   // the bar leaves the drop at its ring
        let from = CGPoint(x: at.x + (edge.square.x - at.x) * a, y: at.y + (edge.square.y - at.y) * a)
        let bar = Path { p in p.move(to: from); p.addLine(to: edge.square) }
        if hc {
            bar.stroke(Tok.hcPaper, style: StrokeStyle(lineWidth: 7))
            bar.stroke(Tok.hcInk, style: StrokeStyle(lineWidth: 3))
            Circle().fill(Tok.hcInk).overlay(Circle().stroke(Tok.hcPaper, lineWidth: 1.5)).frame(width: 8, height: 8).position(edge.crease)
        } else {
            bar.stroke(Tok.sealMuted, style: StrokeStyle(lineWidth: max(2.4, geo.tile * 0.07)))
            Circle().fill(Tok.sealMuted).frame(width: 5.5, height: 5.5).position(edge.crease)
        }
    }
    /// The wax that holds a stone, in the middle of its top, a small print in it.
    private func spot(_ stone: Bool) -> some View {
        let d = geo.tile * 0.24, p = geo.tile * 0.09
        return Circle().fill(hc ? Tok.hcPaper : Tok.sealMuted)
            .overlay { if hc { Circle().stroke(Tok.hcInk, lineWidth: 2.5) } }
            .overlay { Rectangle().stroke(hc ? Tok.hcInk : Tok.paperNew, lineWidth: hc ? 1.5 : 1).frame(width: p, height: p) }
            .frame(width: d, height: d)
            // the paperweight's face, or the block's top facet
            .offset(x: stone && skin != .letter ? geo.tile * 0.03 : 0, y: !stone ? 0 : skin == .letter ? geo.tile * 0.1625 : -geo.tile * 0.074)
    }
    /// It is stuck to nothing here: hollow, until a shadow lies in the gap and it can be crossed.
    private var inGap: some View {
        let d = geo.tile * 0.44
        return ZStack {
            if hc {
                Circle().stroke(Tok.hcPaper, lineWidth: 5)
                Circle().stroke(Tok.hcInk, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            } else { Circle().stroke(Tok.sealMuted.opacity(0.75), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])) }
        }.frame(width: d, height: d)
    }
}

/// From a square's middle towards the crease, on a page laid out as the fixed one or the folding one: the square's own edge, and the page's.
func creaseEdge(_ geo: BookGeometry, _ at: CGPoint, fixed: Bool) -> (square: CGPoint, crease: CGPoint) {
    let d = (fixed ? 1.0 : -1.0) * geo.tile / 2, inset = 4.0
    return geo.horizontal ? (CGPoint(x: at.x, y: at.y - d), CGPoint(x: at.x, y: fixed ? inset : geo.pageSize.height - inset))
        : (CGPoint(x: at.x + d, y: at.y), CGPoint(x: fixed ? geo.pageSize.width - inset : inset, y: at.y))
}

extension GameModel {
    /// How the sealed wax at `c` is drawn; nil: none there. The left page lying aside faces no page.
    func sealView(_ c: Cell) -> Rules.SealView? {
        guard level.isReply else { return nil }
        return c.c < 0 ? (shownTile(c).isSeal ? .apart : nil) : rules.sealView(board, c)
    }
    /// Any wax on the board at all; the layers above are empty otherwise.
    var hasWax: Bool { board.grid.contains { $0.contains { $0 == .wax || $0.isSeal } } }
}

// MARK: - the pair, shut, and the beat that seals it

/// The ring round the drop (which its square draws), shut and open, coming down after the press that made it.
struct WaxRing: View {
    let model: GameModel
    let cell: Cell
    let size: Double
    /// Open, the seal comes down on both squares, and only the drop keeps its ring.
    var stays = true, open = false

    var body: some View {
        if let start = model.wax.pressed[cell] {
            TimelineView(.animation) { ctx in
                WaxRingMark(size: size, t: ctx.date.timeIntervalSince(start), fades: AppSettings.shared.motionReduced, stays: stays, open: open)
            }
        } else if stays && !model.wax.due.contains(cell) { WaxRingMark(size: size, open: open) }
    }
}

/// One moment of it: `t` seconds after the seal starts down. `fades` (Reduce Motion): it appears in 200 ms and nothing moves.
struct WaxRingMark: View {
    let size: Double
    var t = 60.0
    var fades = false, stays = true, open = false
    @Environment(\.highContrast) private var hc

    var body: some View {
        let down = GameModel.sealDown, u = max(0, min(1, t / down)), e = 1 - (1 - u) * (1 - u)
        let scale = fades ? 1 : t < down ? 1.6 - 0.58 * e : 1.02 - 0.02 * max(0, min(1, (t - down) / GameModel.sealSettle))
        let seen = (fades ? max(0, min(1, t / 0.2)) : t < 0 ? 0 : min(1, u * 1.6)) * (stays ? 1 : max(0, min(1, 1 - (t - down) / 0.5)))
        // the one vermilion beat of the volume: the whole square takes the seal's colour, and lets it go
        let flash = fades || t < down ? 0 : max(0, 1 - (t - down) / 0.5)
        ZStack {
            if flash > 0 && !hc { RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Tok.cinnabar.opacity(0.5 * flash)).padding(size * 0.04) }
            Circle().stroke(hc ? Tok.hcInk : Tok.sealMuted, lineWidth: hc ? (open ? 2 : 3) : max(1.6, size * 0.045)).frame(width: size * 0.66, height: size * 0.66)
                .scaleEffect(scale).opacity(seen)
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The shadow a sealed stone no longer casts, going.
struct GoingShade: View {
    let size: Double
    let from: Date
    var body: some View {
        TimelineView(.animation) { ctx in
            ShadeMark(size: size).opacity(1 - max(0, min(1, (ctx.date.timeIntervalSince(from) - GameModel.shadeHold) / GameModel.shadeFade)))
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
