import SwiftUI
import FoldCore

/// The card's two pages, their squares and their margins: left and right of a vertical crease on every device, nothing between
/// the crease and the squares beside it, so the snow of the two pages is one tree.
struct CardGeometry: Equatable {
    let cell: Double, rows: Int
    /// In squares: the outer margin, and the one above the board (the last level's lamp hangs there).
    let side: Double, top: Double
    static let bottom = 0.35

    var page: CGSize { CGSize(width: (4 + side) * cell, height: (Double(rows) + top + Self.bottom) * cell) }

    /// The widest squares that fit, up to 96 pt. On a phone the card runs nearly to the screen's edges: 46 pt at 402 pt wide,
    /// 44 at 375.
    static func make(level: Level, available a: CGSize) -> CardGeometry {
        let rows = level.map.count, top = level.tree == nil ? 0.35 : 1.05, side = a.width < 390 ? 0.15 : 0.2
        let fit = min((a.width - 8) / (8 + 2 * side), a.height / (Double(rows) + top + bottom), 96)
        return CardGeometry(cell: max(30, fit.rounded(.down)), rows: rows, side: side, top: top)
    }

    /// A square's centre in the book (both pages, the crease at `page.width`).
    func center(_ c: Cell) -> CGPoint {
        CGPoint(x: (c.c < 4 ? side + Double(c.c) + 0.5 : 4 + side + Double(c.c) - 4 + 0.5) * cell, y: (top + Double(c.r) + 0.5) * cell)
    }
}

/// The card being played: the side-on turn about the vertical crease (as on the Duo's inner display), drawn as the web card is.
struct CardBoard: View {
    @Bindable var model: GameModel
    let available: CGSize
    let settings = AppSettings.shared
    @Environment(\.highContrast) private var hc
    @Namespace private var rotorSpace
    @State private var drag: (active: Bool, two: Bool, from: Double) = (false, false, 0)
    @State private var globalLeft = 0.0

    var body: some View {
        let geo = CardGeometry.make(level: model.level, available: fitted)
        // the demonstration's peek is one animated value: everything that hangs on the angle has to go through it frame by frame
        Turning(va: min(180, max(0, model.angle + model.rubber + model.tease))) { turned(geo, $0) }
            .onGeometryChange(for: Double.self) { Double($0.frame(in: .global).minX) } action: { globalLeft = $0 }
            .contentShape(Rectangle())
            .gesture(BookPan(began: { _, _ in drag = (true, false, model.angle); model.dragBegan() },
                             changed: { t, touches in panned(t, touches, geo.page.width) },
                             ended: { t, v in released(t, v, geo.page.width) },
                             cancelled: { if drag.active { model.dragCancelled() }; drag.active = false }))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(L10n.t("gridLabel"))
            .accessibilityValue(model.progressValue)
            .accessibilityRotor(Text(L10n.t("rotor.path"))) { entries { $0.isFloor } }
            .accessibilityRotor(Text(L10n.t("rotor.object"))) { entries { [.stone, .wetInk, .goal].contains($0) } }
    }

    private func turned(_ geo: CardGeometry, _ va: Double) -> some View {
        let page = geo.page, hinge = DuoScreen.hingeX.map { Double($0) - globalLeft }
        // shut, the card is half as wide: it moves to the middle (never on the Duo, whose crease is the hinge)
        let shift = hinge == nil ? page.width / 2 * (1 - cos(va * .pi / 180)) / 2 : 0
        return CardPages(model: model, geo: geo, va: va)
            .overlay(alignment: .topLeading) { targets(geo) }
            .overlay(alignment: .topLeading) {
                FoldControl(model: model).frame(width: 24, height: page.height).offset(x: page.width - 12)
            }
            .frame(width: 2 * page.width, height: page.height)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { model.boardRect = $0 }
            .position(x: (hinge ?? available.width / 2) + shift, y: available.height / 2)
            .frame(width: available.width, height: available.height)
    }

    /// Room for both pages with the crease on the Duo's hinge.
    private var fitted: CGSize {
        guard let hinge = DuoScreen.hingeX.map({ Double($0) - globalLeft }) else { return available }
        return CGSize(width: 2 * min(hinge, available.width - hinge), height: available.height)
    }

    // MARK: dragging: the page follows the finger sideways, one page and a third for the whole turn

    private func turn(_ dx: Double, _ w: Double) -> Double { -dx / (w * 1.35) * 180 }
    private func panned(_ t: CGPoint, _ touches: Int, _ w: Double) {
        if touches >= 2 && !drag.two {
            drag.two = true
            if drag.active { model.dragCancelled(); drag.active = false }
        }
        if drag.active { model.dragChanged(drag.from + turn(t.x, w)) }
    }
    private func released(_ t: CGPoint, _ v: CGPoint, _ w: Double) {
        if drag.two { if t.x < -50 && abs(t.x) > abs(t.y) * 1.3 { model.undo() } }   // two fingers left: undo, as in the book
        else if drag.active { model.dragEnded(velocity: turn(v.x, w)) }
        drag = (false, false, 0)
    }

    // MARK: the squares as targets

    private var cells: [Cell] {
        let cols = model.posture == .closed ? 0..<4 : 0..<8
        return (0..<model.board.h).flatMap { r in cols.map { Cell($0, r) } }
    }
    private func entries(_ match: @escaping (Tile) -> Bool) -> some AccessibilityRotorContent {
        ForEach(cells.filter { match(model.board[$0]) || (model.posture == .closed && match(model.board[model.rules.mirror($0.c), $0.r])) }, id: \.self) { c in
            AccessibilityRotorEntry(Text(model.label(c.c, c.r)), id: c, in: rotorSpace)
        }
    }

    private func targets(_ geo: CardGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear.allowsHitTesting(false).accessibilityHidden(true)
            ForEach(cells, id: \.self) { c in
                Color.clear.frame(width: geo.cell, height: geo.cell)
                    .contentShape(Rectangle())
                    .onTapGesture { model.tap(c) }
                    .accessibilityElement()
                    .accessibilityLabel(L10n.spokenText(model.label(c.c, c.r)))
                    .accessibilityIdentifier("tile-\(c.c)-\(c.r)")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.tap(c) }
                    .accessibilityAction(named: L10n.t(model.posture == .closed ? "openAllLabel" : "closeAllLabel")) { model.foldTo(model.posture == .closed ? 0 : 180) }
                    .accessibilityAction(named: L10n.t("undo")) { model.undo() }
                    .accessibilityActions { if model.canRestart { Button(L10n.t("restartLabel")) { model.restart() } } }
                    .accessibilityRotorEntry(id: c, in: rotorSpace)
                    .position(geo.center(c))
                    .accessibilitySortPriority(Double(1000 - c.r * 10 - c.c))
            }
        }
    }
}

/// Draws its content again for every angle on the way when the angle is animated.
private struct Turning<Content: View>: View, Animatable {
    var va: Double
    let content: (Double) -> Content
    var animatableData: Double { get { va } set { va = newValue } }
    var body: some View { content(va) }
}

/// The two pages as drawn at `va` degrees of fold, with everything on them.
private struct CardPages: View {
    let model: GameModel
    let geo: CardGeometry
    let va: Double
    @Environment(\.highContrast) private var hc

    var body: some View {
        let page = geo.page, shut = va >= 150, me = model.figureCell, her = model.goal, whole = model.won && model.angle == 0
        // past upright the page above turns to tracing paper, so the stack can be read
        let veil = va < 110 ? 1 : 1 - 0.72 * min(1, (va - 110) / 70)
        let apart = model.won ? -0.24 * geo.cell : 0
        let trail = whole ? [] : model.trail
        ZStack(alignment: .topLeading) {
            Group {
                CardPage(geo: geo, left: true, grid: model.board.grid, marks: marks, trail: trail, veil: 1, hc: hc)
                if me.c < 4 && !shut { him(at: me, dx: apart) }
            }
            .frame(width: page.width, height: page.height, alignment: .topLeading)

            ZStack(alignment: .topLeading) {
                CardPage(geo: geo, left: false, grid: model.board.grid, marks: [], trail: trail, veil: veil, hc: hc)
                if let her {
                    let at = right(her)
                    // together: the two step apart enough to be seen (mirrored while the page is over)
                    let aside = !model.won ? 0 : model.posture == .closed && me.c < 4 ? -0.2 : 0.2
                    CardFigure(size: geo.cell) { c in
                        let reach: CardDraw.Reach = model.level.tree == nil ? .low : .high
                        CardDraw.lamp(reach, in: c); CardDraw.her(reach, in: c)
                    }
                    .position(x: at.x + aside * geo.cell, y: at.y)
                }
                if me.c >= 4 && !shut { him(at: me, dx: apart - page.width) }
            }
            .frame(width: page.width, height: page.height, alignment: .topLeading)
            .rotation3DEffect(.degrees(-va), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.32)
            .offset(x: page.width, y: model.press * 2)

            // shut, he stands on the stack whichever page is under him
            if shut { him(at: Cell(me.c < 4 ? me.c : 7 - me.c, me.r), dx: apart) }

            Rectangle().fill(hc ? .white : Color(hex: 0xB4D0F6, alpha: 0.18)).frame(width: hc ? 2 : 1, height: page.height).offset(x: page.width - (hc ? 1 : 0.5))
            if model.glow > 0 {
                Capsule().fill(.white).frame(width: 5, height: page.height * model.glow).blur(radius: 3).opacity(0.8 * model.glow)
                    .frame(height: page.height).offset(x: page.width - 2.5)
            }
            if whole { WholeThread(geo: geo, trail: model.trail, progress: model.threadProgress) }
            if whole { him(at: me, dx: -0.24 * geo.cell) }
            if let c = guide { GuideRing(size: geo.cell).position(geo.center(shut && c.c >= 4 ? Cell(7 - c.c, c.r) : c)) }
            GhostHand(model: model, geo: geo)
        }
        .frame(width: 2 * page.width, height: page.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func right(_ c: Cell) -> CGPoint { let p = geo.center(c); return CGPoint(x: p.x - geo.page.width, y: p.y) }
    private func him(at c: Cell, dx: Double) -> some View {
        let p = geo.center(c), s = model.squash
        return CardFigure(size: geo.cell) { CardDraw.him(in: $0) }
            .scaleEffect(x: 1 + 0.15 * s, y: 1 - 0.85 * s).opacity(1 - 0.6 * s)
            .position(x: p.x + dx, y: p.y + 0.35 * s * geo.cell)
            .transition(.identity)   // from the page to the stack at once: no second one of him fading beside the card
    }
    /// The last square of the hint's walk.
    private var guide: Cell? { model.guideOff ? nil : model.guideRoute.last }
    /// Where a stone will come down (level 3): on the paper it faces.
    private var marks: [Cell] {
        guard model.level.mark == true else { return [] }
        return model.board.grid.indices.flatMap { r in (4..<8).filter { model.board[$0, r] == .stone && model.board[7 - $0, r].isFloor }.map { Cell(7 - $0, r) } }
    }
}

/// Something one square big, drawn with room round it (her lamp's glow).
private struct CardFigure: View {
    let size: Double
    let draw: (GraphicsContext) -> Void
    var body: some View {
        Canvas { c, _ in
            c.translateBy(x: 2 * size, y: 2 * size); c.scaleBy(x: size, y: size)
            draw(c)
        }
        .frame(width: 5 * size, height: 5 * size)
    }
}

/// One page: paper, snow, squares, stones, and the thread walked on it.
private struct CardPage: View {
    let geo: CardGeometry
    let left: Bool
    let grid: [[Tile]]
    let marks: [Cell]
    let trail: [Cell]
    let veil: Double
    let hc: Bool

    var body: some View {
        let half = grid.map { Array(left ? $0[0..<4] : $0[4..<8]) }
        ZStack {
            // the card's own shade on the night it lies on
            if !hc { Ellipse().fill(.black.opacity(0.5 * veil)).frame(width: geo.page.width * 0.9, height: 0.7 * geo.cell).blur(radius: 0.25 * geo.cell).offset(y: geo.page.height / 2 - 0.05 * geo.cell) }
            Canvas { c, s in CardDraw.page(CGRect(origin: .zero, size: s), left: left, veil: veil, hc: hc, in: c) }
            // new snow settles in rather than jumping there
            SnowLayer(geo: geo, left: left, half: half).equatable().id(half).transition(.opacity)
            PiecesLayer(geo: geo, left: left, half: half, marks: marks, runs: runs, hc: hc).equatable()
        }
        .animation(AppSettings.shared.motionReduced ? nil : .easeOut(duration: 0.55), value: half)
    }

    /// The thread stays on the page it was walked on; where it crossed inside the shut card it goes on opposite.
    private var runs: [[CGPoint]] {
        var out: [[CGPoint]] = [], on = false
        for p in trail {
            if (p.c < 4) == left {
                if !on { out.append([]) }
                out[out.count - 1].append(CGPoint(x: Double(p.c % 4) + 0.5, y: Double(p.r) + 0.5)); on = true
            } else { on = false }
        }
        return out
    }
}

private struct SnowLayer: View, Equatable {
    let geo: CardGeometry, left: Bool, half: [[Tile]]
    var body: some View {
        Canvas { c, _ in
            c.translateBy(x: (left ? geo.side + 4 : 0) * geo.cell, y: geo.top * geo.cell); c.scaleBy(x: left ? -geo.cell : geo.cell, y: geo.cell)
            func at(_ d: Int, _ r: Int) -> Tile { d < 0 || d >= 4 || r < 0 || r >= half.count ? .empty : half[r][left ? 3 - d : d] }
            func snowed(_ d: Int, _ r: Int) -> Bool { at(d, r) == .wetInk }
            // paper and stones with snow on both sides stand in front of the bough: it runs on behind them
            CardDraw.fill(snow: CardDraw.snow(rows: half.count) { d, r in
                snowed(d, r) || (at(d, r) != .empty && at(d, r) != .goal && snowed(d + 1, r) && (d == 0 || snowed(d - 1, r)))
            }, in: c)
        }
    }
}

private struct PiecesLayer: View, Equatable {
    let geo: CardGeometry, left: Bool, half: [[Tile]], marks: [Cell], runs: [[CGPoint]], hc: Bool
    var body: some View {
        Canvas { c, _ in
            c.translateBy(x: left ? geo.side * geo.cell : 0, y: geo.top * geo.cell)
            let u = geo.cell
            for (r, row) in half.enumerated() { for (x, t) in row.enumerated() {
                let at = CGPoint(x: Double(x) * u, y: Double(r) * u), mid = CGPoint(x: at.x + u / 2, y: at.y + u / 2)
                switch t {
                case .stone:
                    var s = c; s.scaleBy(x: u, y: u)
                    CardDraw.stone(at: CGPoint(x: x, y: r), hc: hc, in: s)
                case .paper, .start, .goal:
                    let tile = Path(roundedRect: CGRect(x: at.x + 0.05 * u, y: at.y + 0.05 * u, width: 0.9 * u, height: 0.9 * u), cornerRadius: 0.144 * u)
                    if !hc { var s = c; s.addFilter(.blur(radius: 2.5)); s.fill(tile.offsetBy(dx: 0, dy: 0.06 * u), with: .color(Color(hex: 0x030E26, alpha: 0.4))) }
                    c.fill(tile, with: .color(hc ? Night.hcTile : Night.tile))
                    let w = hc ? 2 : 1.5
                    c.stroke(Path(roundedRect: CGRect(x: at.x + 0.05 * u + w / 2, y: at.y + 0.05 * u + w / 2, width: 0.9 * u - w, height: 0.9 * u - w), cornerRadius: 0.144 * u - w / 2),
                             with: .color(hc ? .white : Night.edge), lineWidth: w)
                    if marks.contains(Cell(left ? x : x + 4, r)) {
                        let ring = Path(roundedRect: CGRect(x: mid.x - 0.37 * u, y: mid.y - 0.37 * u, width: 0.74 * u, height: 0.74 * u), cornerRadius: 0.26 * u)
                        c.fill(ring, with: .color(Night.stone.opacity(0.3)))
                        c.stroke(ring, with: .color(hc ? .white : Night.stone), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    }
                default:
                    let on = t == .wetInk, d = on ? 2.0 : 1.5
                    c.fill(Path(ellipseIn: CGRect(x: mid.x - d, y: mid.y - d, width: 2 * d, height: 2 * d)), with: .color(on ? Night.dotOnSnow : hc ? .white : Night.dot))
                }
            } }
            c.scaleBy(x: u, y: u)
            for run in runs { CardDraw.stroke(thread: CardDraw.thread(run), in: c) }
        }
    }
}

/// The level is done and the card lies open: the thread in one piece, across the crease where it crossed inside the shut card.
private struct WholeThread: View, Animatable {
    let geo: CardGeometry, trail: [Cell]
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    var body: some View {
        Canvas { c, _ in
            c.translateBy(x: geo.side * geo.cell, y: geo.top * geo.cell); c.scaleBy(x: geo.cell, y: geo.cell)
            let p = CardDraw.thread(trail.map { CGPoint(x: Double($0.c) + 0.5, y: Double($0.r) + 0.5) })
            if progress > 0 { CardDraw.stroke(thread: progress >= 1 ? p : p.trimmedPath(from: 0, to: progress), in: c) }
        }
    }
}

/// The hint's square: a ring of lamplight, breathing (still under Reduce Motion).
private struct GuideRing: View {
    let size: Double
    @State private var dim = false
    var body: some View {
        RoundedRectangle(cornerRadius: 0.16 * size, style: .continuous).stroke(Night.lamp, lineWidth: 3)
            .frame(width: 0.9 * size, height: 0.9 * size)
            .shadow(color: Night.lamp.opacity(0.9), radius: 7)
            .opacity(dim ? 0.4 : 1)
            .onAppear {
                guard !AppSettings.shared.motionReduced else { return }
                withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

/// The hand that shows the fold: the right page drawn over to the left, or back.
private struct GhostHand: View {
    let model: GameModel
    let geo: CardGeometry
    var body: some View {
        let open = model.posture == .closed, w = geo.page.width, a = open ? 0.4 : 1.7, b = open ? 1.6 : 0.6
        Circle().fill(Night.lamp.opacity(0.75))
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .overlay(Circle().stroke(Night.table.opacity(0.55), lineWidth: 2))
            .frame(width: 42, height: 42)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 5)
            .position(x: w * (model.ghost > 1 ? b : a), y: geo.page.height * 0.72)
            .opacity(model.ghost > 0 ? 1 : 0)
    }
}
