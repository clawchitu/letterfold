import SwiftUI
import FoldCore

// 回信笺 (docs/plan-1.2.md §4.0, fold-proto design-vol5.md §3): the same letter paper on both pages, but hers has been written on.
// The writing stays on the right page (the top one on a phone held upright), whoever stands there; a trifold's third page is the back
// of her letter. It is decoration like `IceGrain`: ≈ 1.1:1, never a cue, not drawn in high contrast.

extension Tok {
    /// Her ink, long dry and gone brown; always drawn very thin.
    static let replyInk = Color(hex: 0x5B4A3C)
}

/// Upright lines of a running hand, right to left as a letter is written: a short greeting, the body, a line that ends early, her name low
/// on the page. The characters are put together at random and spell nothing. The same every time.
struct ReplyWriting: View {
    /// The other side of the sheet: the lines run the other way, soft, and the two folds the letter was posted with lie across them.
    var back = false
    var ink = 0.135
    /// The hand's size against the board's (the small book of the chapter opener writes smaller).
    var scale = 1.0

    var body: some View {
        ZStack {
            Canvas { ctx, sz in
                var c = ctx
                if back { c.translateBy(x: sz.width, y: 0); c.scaleBy(x: -1, y: 1); c.addFilter(.blur(radius: 0.55 * scale)) }
                for (path, w) in Self.strokes(sz, scale: scale) {
                    c.stroke(path, with: .color(Tok.replyInk.opacity(back ? ink * 0.8 : ink)), style: StrokeStyle(lineWidth: w * scale, lineCap: .round, lineJoin: .round))
                }
            }
            if back { LetterFolds() }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// The strokes by thickness: the brush just off the paper, half down, pressed.
    private static func strokes(_ sz: CGSize, scale k: Double) -> [(Path, Double)] {
        var pen = ReplyBrush()
        let size = 12.0 * k, pitch = 21.0 * k, margin = 11.0 * k
        let lines = max(1, Int((sz.width - 2 * margin - size) / pitch) + 1)
        let start = (sz.width - Double(lines - 1) * pitch) / 2
        let height = sz.height - 2 * margin
        for i in 0..<lines {
            // from the right: the greeting, the body two characters lower, lines that break off, her name at the foot
            var top = margin + size * 1.8, foot = margin + height - size * 1.5 * pen.rng.next()
            if i == 0 { top = margin; foot = margin + height * 0.34 }
            else if i == lines - 1 { top = margin + height * 0.7; foot = margin + height }
            else if i == lines / 2 { foot = margin + height * 0.6 }
            else if i == lines - 2 { foot = margin + height * 0.45 }
            let x = sz.width - start - Double(i) * pitch
            var y = top, n = 0.0
            pen.lift()
            while y < foot {
                // no two the same size; the line sways a little on its way down
                let h = size * (0.8 + 0.42 * pen.rng.next()), w = size * (0.82 + 0.26 * pen.rng.next())
                if y + h > foot + size * 0.5 { break }
                pen.character(CGRect(x: x - w / 2 + sin(n * 0.6 + Double(i) * 1.7) * size * 0.08, y: y, width: w, height: h))
                y += h + size * (0.1 + 0.14 * pen.rng.next()); n += 1
            }
        }
        return [(pen.thin, 0.45), (pen.half, 0.8), (pen.full, 1.2)]
    }
}

/// The hand that writes: characters put together at random from the parts any brush makes, half of them run into the next.
private struct ReplyBrush {
    var rng = IceRNG(seed: 1705)
    var thin = Path(), half = Path(), full = Path()
    private var last: CGPoint?

    init() {}
    mutating func lift() { last = nil }

    mutating func character(_ r: CGRect) {
        let u = rng.next()
        func part(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: r.minX + x * r.width, y: r.minY + y * r.height, width: w * r.width, height: h * r.height) }
        if u < 0.5 {            // a narrow side and a body
            let k = 0.28 + 0.12 * rng.next()
            self.part(part(0, 0.06, k, 0.86), side: true); self.part(part(k + 0.06, 0, 0.94 - k, 1), side: false)
        } else if u < 0.85 {    // a top and a foot
            let k = 0.36 + 0.14 * rng.next()
            self.part(part(0.08, 0, 0.84, k), side: false); self.part(part(0, k + 0.04, 1, 0.96 - k), side: false)
        } else { self.part(part(0.08, 0.04, 0.84, 0.92), side: false) }
    }

    /// From `a` to `b` (unit square), bowed by `bow`; `press` picks the thickness.
    private mutating func go(_ r: CGRect, _ a: (Double, Double), _ b: (Double, Double), bow: Double = 0, press: Double) {
        if rng.next() < 0.14 { return }   // a quick hand leaves strokes out
        let j = { (v: Double, g: Double) in v + g * 0.36 }
        let p = CGPoint(x: r.minX + j(a.0, rng.next() - 0.5) * r.width, y: r.minY + j(a.1, rng.next() - 0.5) * r.height)
        let q = CGPoint(x: r.minX + j(b.0, rng.next() - 0.5) * r.width, y: r.minY + j(b.1, rng.next() - 0.5) * r.height)
        // half the time the brush never quite left the paper
        if let l = last, hypot(l.x - p.x, l.y - p.y) < 14, rng.next() < 0.75 {
            thin.move(to: l); thin.addQuadCurve(to: p, control: CGPoint(x: (l.x + p.x) / 2 + (p.y - l.y) * 0.18, y: (l.y + p.y) / 2 - (p.x - l.x) * 0.18))
        }
        let c = CGPoint(x: (p.x + q.x) / 2 + bow * (q.y - p.y), y: (p.y + q.y) / 2 - bow * (q.x - p.x))
        func draw(_ s: inout Path) { s.move(to: p); s.addQuadCurve(to: q, control: c) }
        if press * (0.7 + 0.6 * rng.next()) > 0.6 { draw(&full) } else { draw(&half) }
        last = q
    }

    private mutating func part(_ r: CGRect, side: Bool) {
        if side {
            switch Int(rng.next() * 4) {
            case 0: go(r, (0.3, 0.1), (0.7, 0.24), press: 0.7); go(r, (0.1, 0.42), (0.6, 0.52), press: 0.5); go(r, (0.1, 0.95), (0.85, 0.66), press: 0.6)
            case 1: go(r, (0.9, 0), (0.05, 0.42), bow: 0.1, press: 0.6); go(r, (0.55, 0.3), (0.5, 1), press: 0.8)
            case 2: go(r, (0.05, 0.28), (0.95, 0.2), press: 0.5); go(r, (0.55, 0), (0.6, 0.9), bow: -0.05, press: 0.8); go(r, (0.6, 0.9), (0.15, 0.78), press: 0.4); go(r, (0.05, 0.62), (0.95, 0.46), press: 0.4)
            default: go(r, (0.6, 0), (0.15, 0.34), press: 0.6); go(r, (0.15, 0.34), (0.8, 0.4), press: 0.4); go(r, (0.8, 0.4), (0.2, 0.8), bow: 0.12, press: 0.6); go(r, (0.2, 0.8), (0.95, 0.72), press: 0.5)
            }
            return
        }
        switch Int(rng.next() * 8) {
        case 0: go(r, (0.05, 0.3), (0.95, 0.2), press: 0.8); go(r, (0.5, 0), (0.5, 1), bow: 0.04, press: 0.8); go(r, (0.55, 0.55), (0.88, 0.8), press: 0.5)
        case 1: go(r, (0.2, 0.12), (0.85, 0.08), press: 0.6); go(r, (0.85, 0.08), (0.7, 0.9), bow: -0.1, press: 0.8); go(r, (0.7, 0.9), (0.5, 0.78), press: 0.4); go(r, (0.24, 0.44), (0.7, 0.4), press: 0.4)
        case 2: go(r, (0.52, 0), (0.05, 0.95), bow: 0.14, press: 0.6); go(r, (0.4, 0.4), (0.98, 0.95), bow: 0.1, press: 0.9)
        case 3: go(r, (0.12, 0.1), (0.1, 0.85), press: 0.6); go(r, (0.12, 0.1), (0.9, 0.12), press: 0.5); go(r, (0.9, 0.12), (0.8, 0.88), press: 0.7); go(r, (0.2, 0.5), (0.75, 0.46), press: 0.4)
        case 4: go(r, (0.2, 0.1), (0.8, 0.06), press: 0.5); go(r, (0.14, 0.44), (0.86, 0.4), press: 0.5); go(r, (0.02, 0.9), (0.98, 0.84), press: 0.9)
        case 5: go(r, (0.3, 0), (0.12, 0.5), press: 0.5); go(r, (0.12, 0.5), (0.8, 0.36), press: 0.5); go(r, (0.8, 0.36), (0.3, 1), bow: 0.16, press: 0.7)
        case 6: go(r, (0.16, 0.3), (0.24, 0.6), press: 0.7); go(r, (0.46, 0.15), (0.52, 0.5), press: 0.6); go(r, (0.86, 0.14), (0.6, 0.6), press: 0.5); go(r, (0.05, 0.92), (0.95, 0.82), bow: 0.06, press: 0.7)
        default: go(r, (0.1, 0.24), (0.9, 0.14), press: 0.6); go(r, (0.9, 0.14), (0.3, 0.62), bow: 0.05, press: 0.5); go(r, (0.3, 0.62), (0.96, 0.98), bow: 0.22, press: 0.8)
        }
    }
}

/// The letter's own folds, across the back of it: folded in three to be posted. A line of light with its shade under it.
struct LetterFolds: View {
    var body: some View {
        GeometryReader { g in
            ForEach(1..<3, id: \.self) { i in
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .white.opacity(0.45)], startPoint: .top, endPoint: .bottom).frame(height: 3)
                    LinearGradient(colors: [Tok.replyInk.opacity(0.13), .clear], startPoint: .top, endPoint: .bottom).frame(height: 4)
                }
                .offset(y: g.size.height * Double(i) / 3 - 3)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The writing where a page's squares are plain paper: they are pressed into the same sheet, so the lines run on over them, thinner. Never
/// over a stone, a shadow, ink, a key or a door.
struct ReplyWritingOverSquares: View {
    let cells: [(cell: Cell, slot: CGPoint)]
    let plain: Set<Cell>
    let tile: Double
    var back = false

    var body: some View {
        ReplyWriting(back: back, ink: 0.085)
            .mask {
                ZStack(alignment: .topLeading) {
                    Color.clear
                    ForEach(cells.filter { plain.contains($0.cell) }, id: \.cell) { item in
                        RoundedRectangle(cornerRadius: 3, style: .continuous).frame(width: tile - 2, height: tile - 2).position(item.slot)
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension GameModel {
    /// The right page's side of 回信笺 now on show: the writing, or (a trifold's third page, alone or folded over the right one) its back.
    var replyBackShown: Bool { (trifoldFace ?? 0) != 0 }
    /// Squares with nothing on them but the paper: the writing may run over them.
    func plainSquares(_ cells: [(cell: Cell, slot: CGPoint)]) -> Set<Cell> {
        Set(cells.map(\.cell).filter { shade[$0] == nil && (shownTile($0) == .paper || shownTile($0) == .start) })
    }
}
