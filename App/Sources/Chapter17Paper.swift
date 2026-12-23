import SwiftUI
import FoldCore

// 回信笺 (docs/plan-1.2.md §4.0, fold-proto design-vol5.md §3): the same letter paper on both pages, but hers has been written on.
// The writing stays on the right page (the top one on a phone held upright), whoever stands there; a trifold's third page is the back
// of her letter. It is decoration like `IceGrain`: ≈ 1.1:1, never a cue, not drawn in high contrast.

extension Tok {
    /// Her ink, long dry and gone brown; always drawn very thin.
    static let replyInk = Color(hex: 0x5B4A3C)
}

/// Upright lines of a running hand, right to left as a letter is written: every line starts at the same height, they end where they end,
/// and the last one, her name, is short. They are gestures of a brush, not parts of characters (`ReplyBrush`):
/// nothing can be read. The same every time.
struct ReplyWriting: View {
    /// The other side of the sheet: the lines run the other way, soft, and the two folds the letter was posted with lie across them.
    var back = false
    var ink = 0.135

    var body: some View {
        ZStack {
            Canvas { ctx, sz in
                var c = ctx
                if back { c.translateBy(x: sz.width, y: 0); c.scaleBy(x: -1, y: 1); c.addFilter(.blur(radius: 0.55)) }
                for (path, w) in Self.strokes(sz) {   // the back is darker for the blur, which thins it
                    c.stroke(path, with: .color(Tok.replyInk.opacity(back ? ink * 1.7 : ink)), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
                }
            }
            if back { LetterFolds() }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// The strokes for a page of this size, written once: a turning page is drawn again at every degree.
    private static func strokes(_ sz: CGSize) -> [(Path, Double)] {
        if let s = written[sz] { return s }
        if written.count > 11 { written = [:] }   // two pages, two sides, a few layouts
        let s = write(sz)
        written[sz] = s
        return s
    }
    private static var written: [CGSize: [(Path, Double)]] = [:]

    /// By thickness: the brush just off the paper, half down, pressed.
    private static func write(_ sz: CGSize) -> [(Path, Double)] {
        var pen = ReplyBrush()
        let size = 12.0, pitch = 21.0, margin = 13.0
        let lines = max(1, Int((sz.width - 2 * margin - size) / pitch) + 1)
        let start = (sz.width - Double(lines - 1) * pitch) / 2
        let height = sz.height - 2 * margin
        for i in 0..<lines {
            let long = i == lines - 1 ? 0.3 : 0.74 + 0.26 * pen.rng.next()
            let foot = margin + height * long, x = sz.width - start - Double(i) * pitch
            var y = margin, n = 0.0
            pen.lift()
            while true {
                // no two the same size; the line sways a little on its way down
                let h = size * (0.7 + 0.55 * pen.rng.next()), w = size * (0.74 + 0.36 * pen.rng.next())
                if y + h > foot { break }
                pen.character(CGRect(x: x - w / 2 + sin(n * 0.6 + Double(i) * 1.7) * size * 0.08, y: y, width: w, height: h))
                y += h + size * (0.16 + 0.2 * pen.rng.next()); n += 1
            }
        }
        return [(pen.thin, 0.45), (pen.half, 0.8), (pen.full, 1.2)]
    }
}

/// The hand that writes: each character two or three gestures one under the other, mostly run together. A gesture is a turn, a sweep, a
/// loop, a hook or a pair of ticks, all bent; never a straight bar across an upright, never a part standing beside another.
private struct ReplyBrush {
    var rng = IceRNG(seed: 1705)
    var thin = Path(), half = Path(), full = Path()
    private var last: CGPoint?
    private var before = -1

    init() {}
    mutating func lift() { last = nil }

    mutating func character(_ r: CGRect) {
        let parts = r.height < 11 || rng.next() < 0.6 ? 2 : 3   // never one: alone, a gesture can pass for a kana or a 人
        var y = r.minY
        for i in 0..<parts {
            let h = i == parts - 1 ? r.maxY - y : (r.maxY - y) / Double(parts - i) * (0.7 + 0.6 * rng.next())
            // each gesture has its own width and leans to its own side
            let w = r.width * (0.62 + 0.5 * rng.next()), x = r.midX - w / 2 + (rng.next() - 0.5) * r.width * 0.3
            var kind = Int(rng.next() * 6)
            if kind == before { kind = (kind + 1 + Int(rng.next() * 4)) % 6 }
            before = kind
            gesture(kind, CGRect(x: x, y: y, width: w, height: h * 1.4), joined: i > 0 ? 1 : 0.3)
            y += h
        }
    }

    /// Points in the unit square, a curve through them; `press` is how hard the brush lies on each piece (0 the tip, 1 half, 2 full).
    private mutating func line(_ r: CGRect, _ pts: [(Double, Double)], _ press: [Int], joined: Double) {
        let q = pts.map { CGPoint(x: r.minX + ($0.0 + (rng.next() - 0.5) * 0.24) * r.width, y: r.minY + ($0.1 + (rng.next() - 0.5) * 0.2) * r.height) }
        if let l = last, hypot(l.x - q[0].x, l.y - q[0].y) < 13, rng.next() < joined {
            thin.move(to: l); thin.addQuadCurve(to: q[0], control: CGPoint(x: (l.x + q[0].x) / 2 + (q[0].y - l.y) * 0.2, y: (l.y + q[0].y) / 2 - (q[0].x - l.x) * 0.2))
        }
        for k in 0..<(q.count - 1) {
            let a = q[max(0, k - 1)], m = q[k], n = q[k + 1], b = q[min(q.count - 1, k + 2)]
            let c1 = CGPoint(x: m.x + (n.x - a.x) * 0.22, y: m.y + (n.y - a.y) * 0.22), c2 = CGPoint(x: n.x - (b.x - m.x) * 0.22, y: n.y - (b.y - m.y) * 0.22)
            func draw(_ s: inout Path) { s.move(to: m); s.addCurve(to: n, control1: c1, control2: c2) }
            switch press[k] { case 2: draw(&full); case 1: draw(&half); default: draw(&thin) }
        }
        last = q.last
    }

    private mutating func gesture(_ kind: Int, _ r: CGRect, joined: Double) {
        switch kind {
        case 0: line(r, [(0.1, 0.2), (0.92, 0.1), (0.2, 0.62), (0.9, 0.95)], [2, 0, 2], joined: joined)                          // a turn back and out
        case 1: line(r, [(0.8, 0), (0.16, 0.42), (0.7, 0.4), (0.3, 0.98), (0.9, 0.84)], [2, 0, 1, 0], joined: joined)               // down to the left, twice
        case 2: line(r, [(0.3, 0.3), (0.75, 0.08), (0.9, 0.5), (0.4, 0.86), (0.18, 0.5), (0.6, 0.34), (1, 0.8)], [1, 2, 1, 0, 0, 1], joined: joined)   // a loop
        case 3: line(r, [(0, 0.3), (0.6, 0.22), (0.98, 0.3), (0.72, 0.7), (0.5, 1), (0.36, 0.78)], [1, 2, 2, 1, 0], joined: joined)   // over the shoulder, a hook
        case 4:   // two ticks and the stroke that gathers them
            line(r, [(0.14, 0.1), (0.3, 0.38)], [2], joined: joined)
            line(r, [(0.72, 0.02), (0.6, 0.36)], [1], joined: 0.7)
            line(r, [(0.02, 0.82), (0.5, 0.64), (1, 0.8)], [1, 2], joined: 0.7)
        default: line(r, [(0.1, 0.1), (0.24, 0.6), (0.6, 0.9), (0.96, 0.62), (0.86, 0.3)], [2, 1, 1, 0], joined: joined)         // a bowl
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
        ReplyWriting(back: back, ink: 0.06)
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
