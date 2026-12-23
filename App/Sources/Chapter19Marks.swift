import SwiftUI
import FoldCore

// Ch. 19 「封」 (fold-proto design-ch19.md; docs/plan-1.2.md §4.3): wax is paper until the book first shuts; then it and the square facing it
// are one square for good. FoldCore decides all of that (`Rules.sealedAt`, `bridge`, `together`); this file is what it looks and feels like.

// MARK: - what the model remembers of it

struct WaxNews {
    /// Both halves of what the last press sealed, and when the seal starts to come down on them.
    var pressed: [Cell: Date] = [:]
    /// A stone was sealed and the lamp has not been lit since; then, when it was: its old shadow is still there for a moment, and goes.
    var shadeOwed = false, shadeFrom: Date?
    /// The wax would have taken you both: the half each of you leant towards, and how far you lean (0 … 1).
    var refused: (yours: Cell, hers: Cell)?
    var lean = 0.0
}

extension GameModel {
    /// The seal: down in 180 ms, settled in 90, as every seal in the book. The old shadow: seen for 150 ms, gone in 200.
    static let sealDown = 0.18, sealSettle = 0.09, shadeHold = 0.15, shadeFade = 0.2

    // MARK: the press that seals

    /// `later`: the same press printed, glued or opened something. The wax comes last then, on screen as in the rules.
    func noteSealed(_ cells: [Cell], later: Bool) {
        guard cells.count == 2 else { return }
        let first = wax.pressed.isEmpty, rm = settings.motionReduced
        let start = Date.now.addingTimeInterval(rm ? 0 : later ? 0.36 : 0.12)
        for c in cells { wax.pressed[c] = start }
        if cells.contains(where: { game.board[$0].isOpaque }) { wax.shadeOwed = true }
        guard first else { return }   // several drops, one beat
        show(sealedWords(cells), speak: false)
        waxTask?.cancel()
        waxTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSinceNow) + (rm ? 0 : Self.sealDown)))
            guard !Task.isCancelled, let self else { return }
            self.haptics.seal(); self.sound.seal()
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self.wax.pressed = [:] }
        }
    }
    func sealedWords(_ cells: [Cell]) -> String {
        let cols = cells.map { L10n.t("col", ["c": mapCol($0.c, $0.r) + 1]) }   // ch. 20: the third page's own column
        return L10n.t("sealed", ["a": cols[0], "b": cols[1]])
    }

    // MARK: a sealed stone has no shadow

    /// The lamp is lit for the first time since a stone was sealed: what it would have cast is shown once more, going.
    func noteSealedShade() {
        guard wax.shadeOwed, rules.lit(angle) else { return }
        wax.shadeOwed = false; wax.shadeFrom = .now
        waxShadeTask?.cancel()
        waxShadeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.shadeHold + Self.shadeFade))
            if !Task.isCancelled { self?.wax.shadeFrom = nil }
        }
    }
    /// The gap `c` was a sealed stone's to shade: asked of the engine, with the wax still soft.
    func sealedShade(_ c: Cell) -> Bool {
        guard wax.shadeFrom != nil, shade[c] == nil, isGap(c) else { return false }
        var soft = board
        for r in 0..<soft.h { for q in 0..<soft.w where soft[q, r].isSeal { soft[q, r] = .wax } }
        return rules.shadows(soft, angle)[c].map { $0 >= 0 && rules.sealedAt(board, Cell($0, c.r)) } ?? false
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
        guard abs(c.c - char.c) + abs(c.r - char.r) == 1, let hers = rules.together(board, char, c, posture, shade) else { return false }
        refusedAtWax(yours: c, hers: hers)
        show(L10n.t("no.together"))
        return true
    }
    /// Where one of you is drawn, `at` giving the squares' places; Reduce Motion: nobody moves, you both dim (`refusedDim`).
    func leant(_ c: Cell, you: Bool, _ at: (Cell) -> CGPoint) -> CGPoint {
        let a = at(c)
        guard let to = wax.refused, !settings.motionReduced else { return a }
        let b = at(you ? to.yours : to.hers)
        return CGPoint(x: a.x + (b.x - a.x) * 0.5 * wax.lean, y: a.y + (b.y - a.y) * 0.5 * wax.lean)
    }
    var refusedDim: Double { settings.motionReduced && wax.refused != nil ? 1 - 0.55 * wax.lean : 1 }

    // MARK: the way across

    /// Standing on `c` you can step over the wax: not out of the stone it is stuck to, nor out of a gap with no shadow in it.
    func crossesFrom(_ c: Cell) -> Bool { rules.bridge(board, c) != nil && (board[c].isFloor || shade[c] != nil && !board[c].isBlock) }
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

    /// A new level, a restart, an undo, a death: nothing of the wax is still under way.
    func clearWax() {
        waxTask?.cancel(); waxShadeTask?.cancel(); waxLeanTask?.cancel()
        wax = WaxNews()
    }
}

// MARK: - the drop

/// Sealing wax (§4.3): a round drop in the seals' red, 0.44 of the square, a small square print in its middle. Glue is a teardrop in amber:
/// neither shape nor colour is shared. High contrast: a black ring, the square inside it. (`WaxDrop` is the chapter opener's, a drop alone.)
/// On a trifold (ch. 20) sealed wax can be off the square it is stuck to: a bridge broken on either side of it. Or the square is the one under
/// it, the third page folded in: the ring of a shut stack, no bridge.
struct WaxTile: View {
    let size: Double
    var seal: Rules.SealView?
    /// The bridge would run up and down the screen (the crease lies across it).
    var upright = true
    @Environment(\.highContrast) private var hc

    var body: some View {
        let d = size * 0.44
        ZStack {
            if seal == .apart { stubs }
            if seal == .below { WaxRingMark(size: size) }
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
    private var stubs: some View {
        let bar = Path { p in
            for (a, b) in [(0.06, 0.2), (0.8, 0.94)] {
                p.move(to: upright ? CGPoint(x: size / 2, y: size * a) : CGPoint(x: size * a, y: size / 2))
                p.addLine(to: upright ? CGPoint(x: size / 2, y: size * b) : CGPoint(x: size * b, y: size / 2))
            }
        }
        return ZStack {
            if hc { bar.stroke(Tok.hcPaper, style: StrokeStyle(lineWidth: 7)) }
            bar.stroke(hc ? Tok.hcInk : Tok.sealMuted, style: StrokeStyle(lineWidth: hc ? 3 : max(2.4, size * 0.07)))
        }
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

/// On an open page (§4.3): where you can step over a sealed pair, a short bar on the half from the square towards the crease, and a red dot on
/// the page's edge at the crease, in that row: the halves may lie far apart, and the dots say that this row is open. A sealed stone has
/// a spot of wax instead. `back`: the lifted page seen from behind, laid out on the page under it.
struct WaxLayer: View {
    let model: GameModel
    let geo: BookGeometry
    let page: Spread.Page
    var back = false
    /// The drops too, faint as glue is through the lit sheet: `LiftedSquares` draws no objects.
    var drops = false
    @Environment(\.highContrast) private var hc

    var body: some View {
        let rules = model.rules, board = model.board, n = model.config.columnsPerPage
        let all = !model.hasWax ? [] : (0..<board.h).flatMap { r in (page == .fixed ? 0..<n : n..<2 * n).map { Cell($0, r) } }
        let cells = all.filter { rules.sealedAt(board, $0) }
        ZStack(alignment: .topLeading) {
            if drops {
                ForEach(all.filter { board[$0] == .wax || board[$0].isSeal }, id: \.self) { c in
                    WaxTile(size: geo.tile, seal: model.sealView(c), upright: geo.horizontal).opacity(hc ? 1 : 0.75).position(geo.center(Cell(rules.mirror(c.c), c.r)))
                }
            }
            ForEach(cells, id: \.self) { c in
                let at = geo.center(back ? Cell(rules.mirror(c.c), c.r) : c)
                if model.crossesFrom(c) { half(at, fromDrop: rules.sealed(board, c)) }
                else if board[c].isOpaque { spot.position(x: at.x + geo.tile * 0.19, y: at.y + geo.tile * 0.12) }
            }
        }
        .frame(width: geo.pageSize.width, height: geo.pageSize.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    @ViewBuilder private func half(_ at: CGPoint, fromDrop: Bool) -> some View {
        let edge = creaseEdge(geo, at, fixed: page == .fixed || back), a = fromDrop ? 0.44 : 0.0   // the bar leaves the drop at its rim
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
    private var spot: some View {
        Circle().fill(hc ? Tok.hcPaper : Tok.sealMuted).overlay(Circle().stroke(hc ? Tok.hcInk : Tok.paperNew.opacity(0.8), lineWidth: hc ? 2.5 : 1))
            .frame(width: geo.tile * 0.2, height: geo.tile * 0.2)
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

/// The shut stack of a sealed pair: a closed ring round the drop (which its square draws), coming down with the press that made it.
struct WaxRing: View {
    let model: GameModel
    let cell: Cell
    let size: Double

    var body: some View {
        if let start = model.wax.pressed[cell] {
            TimelineView(.animation) { ctx in WaxRingMark(size: size, t: ctx.date.timeIntervalSince(start), fades: AppSettings.shared.motionReduced) }
        } else { WaxRingMark(size: size) }
    }
}

/// One moment of it: `t` seconds after the seal starts down. `fades` (Reduce Motion): it appears in 200 ms and nothing moves.
struct WaxRingMark: View {
    let size: Double
    var t = 60.0
    var fades = false
    @Environment(\.highContrast) private var hc

    var body: some View {
        let down = GameModel.sealDown, u = max(0, min(1, t / down)), e = 1 - (1 - u) * (1 - u)
        let scale = fades ? 1 : t < down ? 1.6 - 0.58 * e : 1.02 - 0.02 * max(0, min(1, (t - down) / GameModel.sealSettle))
        let seen = fades ? max(0, min(1, t / 0.2)) : t < 0 ? 0 : min(1, u * 1.6)
        // the one vermilion beat of the volume: the whole square takes the seal's colour, and lets it go
        let flash = fades || t < down ? 0 : max(0, 1 - (t - down) / 0.5)
        ZStack {
            if flash > 0 && !hc { RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Tok.cinnabar.opacity(0.5 * flash)).padding(size * 0.04) }
            Circle().stroke(hc ? Tok.hcInk : Tok.sealMuted, lineWidth: hc ? 3 : max(1.6, size * 0.045)).frame(width: size * 0.66, height: size * 0.66)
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
