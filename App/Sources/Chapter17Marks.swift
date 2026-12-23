import SwiftUI
import FoldCore

// 卷五《回信》 (fold-proto design-vol5.md §3): a letter paper a shade warmer than the vellum, that lets a fifth of the light through.
extension PaperState {
    /// 回信笺; her page has been written on (Chapter17Paper.swift).
    static let reply = PaperState(color: Color(hex: 0xF4EFE4), translucency: 0.2, inkSaturation: 0.86, backlit: true, thread: Day.threadAged,
                                  backlight: 0.5, skin: .letter, written: true, balls: true)
}

// MARK: - her figure (docs/plan-1.2.md §4.0, step D2a)

/// The recipient as the model has her now: her step, her wait, her lamp, her dent. Every rendering of the book draws this one view.
struct HerFigure: View {
    let model: GameModel
    /// The square's side where she is drawn (the camera scales it).
    let tile: Double
    var rim = false
    private var pose: HerPose { model.herPose }

    var body: some View {
        // a stone stopped at her feet (ch. 18): her lamp swings on its pole until it has died away
        if let since = pose.joltAt { TimelineView(.animation) { ctx in figure(swing: HerPose.swing(ctx.date.timeIntervalSince(since))) } } else { figure(swing: 0) }
    }

    private func figure(swing: Double) -> some View {
        let still = AppSettings.shared.motionReduced
        // a wait: she checks herself, a little back on her heels, and the lamp swings and hangs low
        return Recipient(frame: pose.frame, droop: (pose.waiting ? 18 : 0) + swing, lampLit: model.herLampLit, flare: model.herLampFlare, rim: rim, poleEdge: true)
            .rotationEffect(.degrees(pose.waiting ? 4 : 0), anchor: .bottom)
            .animation(still ? nil : .spring(response: 0.32, dampingFraction: 0.5), value: pose.waiting)
            .scaleEffect(x: pose.right ? -1 : 1)
            .frame(width: tile * 0.62, height: tile * 0.84)
            .opacity(model.refusedDim)
            .modifier(LostFigure(loss: model.loss?.yours == false ? model.loss : nil, shown: model.lossShown))
            .modifier(FigureProbe(id: "figure.her"))
    }
}

/// Her on a page laid out flat (the lying pages, the standing page's front, the shut stack), as `PuppetLayer` is you.
struct HerLayer: View {
    let model: GameModel
    let geo: BookGeometry
    let at: CGPoint
    var rim = false

    var body: some View {
        if let c = model.her {
            let t = model.board[c], still = AppSettings.shared.motionReduced
            ZStack(alignment: .topLeading) {
                HerFigure(model: model, tile: geo.tile, rim: rim || t == .ink || t == .wetInk || (model.shade[c] != nil && !t.isFloor))
                    .position(x: at.x + model.meetShift(c, geo.tile), y: at.y - geo.tile * 0.12)
                    .modifier(CraneCarry(fx: model.craneFX[c], size: geo.tile))
                    // Reduce Motion: she fades from square to square instead of walking
                    .id(still ? model.herPose.steps : 0)
                    .transition(.opacity)
            }
            // she sets out after you; an undo, a restart or a death counts no step and moves her at once
            .animation(still ? .linear(duration: 0.2) : .easeInOut(duration: 0.24).delay(GameModel.herDelay), value: model.herPose.steps)
            .allowsHitTesting(false)
        }
    }
}

// MARK: - the lifted page while it leans

extension GameModel {
    /// The lifted page is stepped on while it leans: chapter 8's always, on a reply level whenever you stand on it (shut17, ride17).
    /// Or while sealed wax leads up to it (ch. 19).
    var liftedPageWalked: Bool { liftedPageLive || youOnLiftedPage || waxLeadsUp }
    /// Its squares are then drawn through the sheet, or nobody could tell where to step; with only her up there, her own square is enough.
    /// Chapter 8 draws its own.
    func liftedSquareShown(_ c: Cell) -> Bool {
        rules.lit(angle) && shownTile(c).isFloor && (youOnLiftedPage || waxLeadsUp || c == her || rules.isThird(c, board) && thirdPageStood)   // ch. 20: the third page beyond it
    }
    private var youOnLiftedPage: Bool { level.isReply && rules.isRight(figureCell.c) }
}

/// The lifted page's squares seen from behind, in fixed-page coordinates like `CanopyStones`: the shut stack's dashed outline for a
/// square of the top page. Only outlines, since the squares and the shadows under the sheet have to stay readable; but whoever stands
/// up there has her square whole, or she would seem to stand on the stone that lies beneath it.
struct LiftedSquares: View {
    let model: GameModel
    let geo: BookGeometry
    @Environment(\.highContrast) private var hc

    var body: some View {
        let cells = (0..<model.board.h).flatMap { r in model.liftedColumns.map { Cell($0, r) } }.filter(model.liftedSquareShown)
        ZStack(alignment: .topLeading) {
            ForEach(cells, id: \.self) { c in
                let stood = c == model.figureCell || c == model.her, square = RoundedRectangle(cornerRadius: 3, style: .continuous).inset(by: hc ? 3 : 2)
                square.fill(stood ? (hc ? Tok.hcPaper : Tok.paperNew.opacity(0.8)) : .clear)
                    .overlay { square.stroke(hc ? Tok.hcInk : Tok.edgeUpper, style: StrokeStyle(lineWidth: hc ? 3 : 2, dash: stood ? [] : hc ? [7, 4] : [5, 4])) }
                    .frame(width: geo.tile, height: geo.tile)
                    .modifier(Shake(trigger: model.shake[c] ?? 0))
                    .position(geo.center(Cell(model.rules.mirror(c.c), c.r)))
            }
            WaxLayer(model: model, geo: geo, page: .folding, back: true, drops: true)   // ch. 19
        }
        .frame(width: geo.pageSize.width, height: geo.pageSize.height, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Whoever stands on the leaning page on the side-on turn, same coordinates (the camera book draws them upright instead).
struct LiftedFigures: View {
    let model: GameModel
    let geo: BookGeometry

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let h = model.her, model.rules.isRight(h.c) { HerLayer(model: model, geo: geo, at: model.leant(h, you: false, seen), rim: true) }
            if model.rules.isRight(model.figureCell.c) { PuppetLayer(model: model, geo: geo, at: model.leant(model.figureCell, you: true, seen), rim: true) }
        }
        .frame(width: geo.pageSize.width, height: geo.pageSize.height, alignment: .topLeading)
    }
    private func seen(_ c: Cell) -> CGPoint { geo.center(Cell(model.rules.mirror(c.c), c.r)) }
}
