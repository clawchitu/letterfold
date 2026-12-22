import SwiftUI
import FoldCore

/// 《半棵树》's drawing, after the web card's draw.js: snow, stones, the two paper people, the thread. All paths are in squares
/// (1 = one square), y down from the board's top edge; snow is drawn per page in "distance from the crease" (0 at the crease, 4 at
/// the outer edge) and mirrored for the left page, so a snowed square and its print are one shape and the halves meet on the crease.
enum CardDraw {
    // MARK: snow

    /// One page of snow, bottom row first. `has(d, r)`: is there snow `d` squares from the crease on row `r`?
    /// Each row is one bough: its outer end slopes, wide at the bottom and tucked in under the bough above.
    static func snow(rows: Int, _ has: (Int, Int) -> Bool) -> [(path: Path, row: Int)] {
        var out: [(Path, Int)] = []
        for r in (0..<rows).reversed() {
            for a in 0..<4 where has(a, r) && !(a > 0 && has(a - 1, r)) {
                var b = a
                while b < 4 && has(b, r) { b += 1 }
                out.append((bough(a, b, r, has), r))
            }
        }
        return out
    }

    private static func bough(_ a: Int, _ b: Int, _ row: Int, _ has: (Int, Int) -> Bool) -> Path {
        let top = (a..<b).filter { has($0, row - 1) }, flush = a == 0, peak = top.isEmpty
        let A = Double(a), B = Double(b), r = Double(row)
        /// x of the top corner at an open end
        func edge(_ end: Int, _ dir: Double) -> Double {
            if has(dir > 0 ? end - 1 : end, row - 1) { return Double(end) - dir * 0.36 }
            if let lo = top.min(), let hi = top.max() { return dir > 0 ? Double(hi) + 0.98 : Double(lo) + 0.02 }
            return flush ? 0.05 : Double(end) - dir * min(0.42, (B - A) * 0.42)
        }
        let o = edge(b, 1), i = flush ? 0 : edge(a, -1)
        let y0 = r + (peak ? (flush ? 0.04 : 0.14) : -0.04), y1 = r + 0.97, tipO = B + 0.07, tipI = A - 0.07
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        return Path { p in
            p.move(to: at(i, y0))
            if peak && !flush { p.addQuadCurve(to: at(o, y0), control: at((i + o) / 2, y0 - 0.12)) } else { p.addLine(to: at(o, y0)) }
            // the slope, then a rounded, slightly lifted tip
            p.addCurve(to: at(tipO, r + 0.86), control1: at(o + (B - o) * 0.28, r + 0.42), control2: at(B - 0.16, r + 0.72))
            p.addQuadCurve(to: at(B - 0.12, y1), control: at(tipO + 0.03, r + 0.99))
            // the lower edge hangs in soft scallops, one per square
            var x = B - 0.12
            for d in (a..<b).reversed() {
                let to = d > a ? Double(d) : flush ? 0 : A + 0.12
                p.addQuadCurve(to: at(to, y1), control: at((x + to) / 2, y1 + (has(d, row + 1) ? 0.2 : 0.1)))
                x = to
            }
            if !flush {
                p.addQuadCurve(to: at(tipI, r + 0.86), control: at(tipI - 0.03, r + 0.99))
                p.addCurve(to: at(i, y0), control1: at(A + 0.16, r + 0.72), control2: at(i - (i - A) * 0.28, r + 0.42))
            }
            p.closeSubpath()
        }
    }

    /// The closing picture's ground: one low bank of snow under the whole tree, from row `r` down, from edge to edge.
    static func ground(_ r: Double) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: r - 0.06))
            p.addCurve(to: CGPoint(x: 4.35, y: r + 0.14), control1: CGPoint(x: 1.4, y: r - 0.12), control2: CGPoint(x: 2.6, y: r - 0.02))
            p.addLine(to: CGPoint(x: 4.35, y: r + 1.35)); p.addLine(to: CGPoint(x: 0, y: r + 1.35)); p.closeSubpath()
        }
    }

    static func fill(snow boughs: [(path: Path, row: Int)], in c: GraphicsContext) {
        for b in boughs {
            let box = b.path.boundingRect
            c.fill(b.path.offsetBy(dx: 0, dy: 0.09), with: .color(Night.snowShade))
            c.fill(b.path, with: .linearGradient(Gradient(stops: [.init(color: .white, location: 0), .init(color: Night.snowMid, location: 0.55), .init(color: Night.snowLow, location: 1)]),
                                                startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
        }
    }

    // MARK: the thread

    /// A soft line through the squares walked: only the turns are kept, and every sideways run hangs from its two ends.
    static func thread(_ pts: [CGPoint]) -> Path {
        guard pts.count > 1 else { return Path() }
        func sign(_ v: Double) -> Int { v > 0 ? 1 : v < 0 ? -1 : 0 }
        let turns = pts.enumerated().filter { i, p in
            guard i > 0, i < pts.count - 1 else { return true }
            let a = pts[i - 1], b = pts[i + 1]
            return sign(p.x - a.x) != sign(b.x - p.x) || sign(p.y - a.y) != sign(b.y - p.y)
        }.map(\.element)
        var q = [turns[0]]
        for (a, b) in zip(turns, turns.dropFirst()) {
            let w = abs(b.x - a.x)
            if w > 0.6 { q.append(CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + min(0.42, 0.06 + w * 0.07))) }
            q.append(b)
        }
        return Path { path in
            path.move(to: q[0])
            for i in 0..<q.count - 1 {   // Catmull–Rom, a little tight
                let a = i > 0 ? q[i - 1] : q[i], b = q[i], c = q[i + 1], e = i + 2 < q.count ? q[i + 2] : c
                let l = hypot(c.x - b.x, c.y - b.y)
                func h(_ u: CGPoint, _ v: CGPoint) -> CGPoint {
                    let x = v.x - u.x, y = v.y - u.y, m = max(hypot(x, y), 1e-6), s = min(m * 0.21, l * 0.4) / m
                    return CGPoint(x: x * s, y: y * s)
                }
                let t0 = h(a, c), t1 = h(b, e)
                path.addCurve(to: c, control1: CGPoint(x: b.x + t0.x, y: b.y + t0.y), control2: CGPoint(x: c.x - t1.x, y: c.y - t1.y))
            }
        }
    }

    static func stroke(thread p: Path, in c: GraphicsContext) {
        c.stroke(p, with: .color(Night.threadEdge), style: StrokeStyle(lineWidth: 0.105, lineCap: .round, lineJoin: .round))
        c.stroke(p, with: .color(Night.thread), style: StrokeStyle(lineWidth: 0.065, lineCap: .round, lineJoin: .round))
    }

    /// The knot: two loops, two tails.
    static func knot(at p: CGPoint, in c: GraphicsContext) {
        var c = c
        c.translateBy(x: p.x, y: p.y)
        stroke(thread: knotPath, in: c)
        c.fill(Path(ellipseIn: CGRect(x: -0.055, y: -0.055, width: 0.11, height: 0.11)), with: .color(Night.thread))
    }
    private static let knotPath = svg("M0 0C-26-22-34 8 0 0C26-22 34 8 0 0M0 0c-4 12-10 18-16 24M0 0c4 12 9 20 17 25")

    /// The gift on the tip of the tree: a small box over the crease, `p` the middle of its foot; the thread comes up its front into the bow.
    static func gift(at p: CGPoint, in c: GraphicsContext) {
        var c = c
        c.translateBy(x: p.x, y: p.y)
        let w = 0.5, h = 0.36, box = Path(roundedRect: CGRect(x: -w / 2, y: -h, width: w, height: h), cornerRadius: 0.04)
        c.stroke(box, with: .color(Night.cream), style: StrokeStyle(lineWidth: 0.09, lineJoin: .round))
        c.fill(box, with: .color(Night.tile))
        c.stroke(Path { $0.move(to: CGPoint(x: 0, y: 0.07)); $0.addLine(to: CGPoint(x: 0, y: -h)) }, with: .color(Night.thread), lineWidth: 0.06)
        c.translateBy(x: 0, y: -h - 0.03)
        stroke(thread: bowPath, in: c)
        c.fill(Path(ellipseIn: CGRect(x: -0.055, y: -0.055, width: 0.11, height: 0.11)), with: .color(Night.thread))
    }
    private static let bowPath = svg("M0 0C-26-22-34 8 0 0C26-22 34 8 0 0M0 0c-3 6-7 9-11 12M0 0c3 6 7 9 11 12")   // short tails, so the box shows

    // MARK: stones, people, the lamp (one square each)

    private static let stonePath = svg("M17 63C12 38 28 17 52 17c22 0 35 18 33 42-1 17-14 25-34 25-19 0-31-6-34-21z")
    private static let stoneCap = svg("M24 42C28 25 40 17 52 17c15 0 26 9 31 23-6-5-11 2-17-1-6-4-9 5-16 1-7-3-11 6-16 2-4-2-7 1-10 0z")
    static func stone(at p: CGPoint, hc: Bool, in c: GraphicsContext) {
        var c = c
        c.translateBy(x: p.x + 0.02, y: p.y + 0.02); c.scaleBy(x: 0.96, y: 0.96)
        c.fill(stonePath, with: .color(Night.stone))
        c.stroke(stonePath, with: .color(hc ? .white : Night.stoneEdge), lineWidth: hc ? 0.045 : 0.03)
        c.fill(stoneCap, with: .color(Night.snow))
    }

    /// Where she holds the lamp: out over the next square; over the tip of the tree; the closing picture's.
    enum Reach { case low, high, end }

    private static let head = svg("M60 25a12 12 0 1 1-24 0a12 12 0 1 1 24 0z"), coat = svg("M48 36c-12 0-17 14-20 50h40c-3-36-8-50-20-50z")
    private static let stickCut = svg("M62 52l14 6M76 44v42"), stick = svg("M60 51l16 7M76 44v42")
    static func him(in c: GraphicsContext) {
        person([head, coat], arm: stick, armCut: stickCut, Night.figure, in: c)
    }
    private static let herHead = svg("M65.5 27a11.5 11.5 0 1 1-23 0a11.5 11.5 0 1 1 23 0z"), bun = svg("M70.5 14a6.5 6.5 0 1 1-13 0a6.5 6.5 0 1 1 13 0z")
    private static let dress = svg("M54 37c-11 0-15 13-20 49h44c-4-36-12-49-24-49z")
    private static let arms: [Reach: Path] = [.low: svg("M46 50L26 40"), .high: svg("M46 50L22 26L4 -14"), .end: svg("M46 50L8 6L-38 -61")]
    static func her(_ reach: Reach, in c: GraphicsContext) {
        person([herHead, bun, dress], arm: arms[reach]!, armCut: arms[reach]!, Night.her, in: c)
    }
    private static func person(_ parts: [Path], arm: Path, armCut: Path, _ ink: Color, in c: GraphicsContext) {
        let edge = StrokeStyle(lineWidth: 0.09, lineCap: .round, lineJoin: .round)
        for p in parts { c.fill(p, with: .color(Night.cream)); c.stroke(p, with: .color(Night.cream), style: edge) }
        c.stroke(armCut, with: .color(Night.cream), style: edge)
        for p in parts { c.fill(p, with: .color(ink)) }
        c.stroke(arm, with: .color(ink), style: StrokeStyle(lineWidth: 0.04, lineCap: .round))
    }

    /// The lamp and its glow, in the square of whoever holds it.
    static func lamp(_ reach: Reach, in c: GraphicsContext) {
        // the lamp's box in the square (style.css .lamp-box), its 60 × 80 drawing fitted inside, and the glow's box
        let box: CGRect = switch reach {
        case .low: CGRect(x: 0, y: 0.34, width: 0.44, height: 0.58)
        case .high: CGRect(x: -0.22, y: -0.57, width: 0.44, height: 0.58)
        case .end: CGRect(x: -0.77, y: -1.38, width: 0.78, height: 1.04)
        }
        let at = CGPoint(x: box.midX, y: box.midY), far = (reach == .end ? 3.8 : 2.7) / 2 * 2.0.squareRoot()
        c.fill(Path(ellipseIn: CGRect(x: at.x - far * 0.68, y: at.y - far * 0.68, width: far * 1.36, height: far * 1.36)),
               with: .radialGradient(Gradient(stops: [.init(color: Night.lamp.opacity(0.5), location: 0), .init(color: Night.lamp.opacity(0.16), location: 0.38 / 0.68), .init(color: Night.lamp.opacity(0), location: 1)]),
                                     center: at, startRadius: 0, endRadius: far * 0.68))
        let k = min(box.width / 60, box.height / 80)
        var c = c
        c.translateBy(x: at.x - 30 * k, y: at.y - 40 * k); c.scaleBy(x: k, y: k)
        let line = StrokeStyle(lineWidth: 4, lineCap: .round)
        c.stroke(Path { $0.move(to: CGPoint(x: 30, y: 2)); $0.addLine(to: CGPoint(x: 30, y: 16)); $0.move(to: CGPoint(x: 20, y: 20)); $0.addLine(to: CGPoint(x: 40, y: 20)) }, with: .color(Night.lampLine), style: line)
        let glass = Path(roundedRect: CGRect(x: 16, y: 20, width: 28, height: 36), cornerRadius: 9)
        c.fill(glass, with: .color(Night.lamp)); c.stroke(glass, with: .color(Night.lampLine), lineWidth: 3)
        c.stroke(Path { $0.move(to: CGPoint(x: 20, y: 58)); $0.addLine(to: CGPoint(x: 40, y: 58)) }, with: .color(Night.lampLine), style: line)
    }

    // MARK: paper

    /// One page of the card: the paper, a little darker into the fold, a hairline of light round its edge.
    static func page(_ r: CGRect, left: Bool, veil: Double = 1, hc: Bool, in c: GraphicsContext) {
        let p = sheet(r, left: left)
        c.fill(p, with: .color((hc ? Night.hcPaper : Night.paper).opacity(veil)))
        if !hc {
            let w = r.width * 0.1, x = left ? r.maxX : r.minX
            c.fill(p, with: .linearGradient(Gradient(colors: [Color(hex: 0x000A23, alpha: 0.2 * veil), Color(hex: 0x000A23, alpha: 0)]),
                                            startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: left ? x - w : x + w, y: 0)))
        }
        c.stroke(sheet(r.insetBy(dx: 0.5, dy: 0.5), left: left), with: .color(hc ? .white : Color(hex: 0xB4D0F6, alpha: 0.16)), lineWidth: hc ? 1.5 : 1)
    }
    static func sheet(_ r: CGRect, left: Bool) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: left ? 14 : 0, bottomLeadingRadius: left ? 14 : 0, bottomTrailingRadius: left ? 0 : 14, topTrailingRadius: left ? 0 : 14).path(in: r)
    }

    // MARK: SVG path data, 100 to the square

    static func svg(_ d: String) -> Path {
        var nums: [Double] = [], cmd: Character = "M", at = CGPoint.zero, start = CGPoint.zero, path = Path()
        let k = 0.01
        func flush() {
            let rel = cmd.isLowercase, need = ["M": 2, "L": 2, "H": 1, "V": 1, "C": 6, "Q": 4, "A": 7][Character(cmd.uppercased())] ?? 0
            if cmd == "z" || cmd == "Z" { path.closeSubpath(); at = start; return }
            var i = 0
            while need > 0 && i + need <= nums.count {
                let n = Array(nums[i..<i + need]); i += need
                func pt(_ j: Int) -> CGPoint { CGPoint(x: n[j] * k + (rel ? at.x : 0), y: n[j + 1] * k + (rel ? at.y : 0)) }
                switch Character(cmd.uppercased()) {
                case "M": at = pt(0); start = at; path.move(to: at)
                case "L": at = pt(0); path.addLine(to: at)
                case "H": at.x = n[0] * k + (rel ? at.x : 0); path.addLine(to: at)
                case "V": at.y = n[0] * k + (rel ? at.y : 0); path.addLine(to: at)
                case "C": let a = pt(0), b = pt(2), e = pt(4); path.addCurve(to: e, control1: a, control2: b); at = e
                case "Q": let a = pt(0), e = pt(2); path.addQuadCurve(to: e, control: a); at = e
                case "A":   // the circles only: half a turn, clockwise on screen
                    let e = pt(5), m = CGPoint(x: (at.x + e.x) / 2, y: at.y)
                    path.addArc(center: m, radius: n[0] * k, startAngle: .degrees(at.x > e.x ? 0 : 180), endAngle: .degrees(at.x > e.x ? 180 : 360), clockwise: false)
                    at = e
                default: break
                }
            }
        }
        var word = "", first = true
        func number() { if let v = Double(word) { nums.append(v) }; word = "" }
        for ch in d {
            if ch.isLetter { number(); if !first { flush() }; first = false; cmd = ch; nums = [] }
            else if ch == "-" { number(); word = "-" }
            else if ch == " " || ch == "," { number() }
            else { word.append(ch) }
        }
        number(); flush()
        return path
    }
}
