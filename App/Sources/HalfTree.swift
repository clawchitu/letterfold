import SwiftUI
import FoldCore

/// The closing picture (docs/xmas-1.1.1.md; the web card's main.js `finale` and style.css): the finished tree across the
/// crease on a bank of snow, her lamp over its tip for a star, the two of them either side of it, and the way this player
/// walked as a ribbon, tied round a gift at the top. `progress` draws the ribbon on, from the foot of the tree, and he walks up
/// with it; `tied` is the gift coming up out of the snow after that.
struct HalfTreeView: View, Animatable {
    var ribbon: [Cell]
    var progress: Double = 1
    var tied: Double = 1
    var animatableData: AnimatablePair<Double, Double> { get { .init(progress, tied) } set { progress = newValue.first; tied = newValue.second } }
    @Environment(\.highContrast) private var hc

    /// The gift on the tip of the tree. false: the ribbon ends in a knot there, as before, and nothing speaks of a gift.
    static let hasGift = true
    /// 「圣诞快乐。」 under the last line, on the screen and in the picture that is sent. false: it is in neither.
    static let hasWish = true

    // in squares: the card's margins, the ground's top edge along the foot of the tree, where the ribbon is tied
    static let side = 0.35, top = 1.3, bottom = 0.35
    static let level = try! LevelPack.xmas().levels[3]
    static let widths = level.tree ?? [1, 2, 3, 3, 4, 4]
    static let knot = CGPoint(x: 4, y: hasGift ? 0.84 : 0.62)
    static var size: CGSize { CGSize(width: 8 + 2 * side, height: Double(widths.count + 1) + top + bottom) }
    /// How far the lamp's glow and the shadow reach past the card.
    private static let spill = 1.4

    /// The square's size in a frame, and the card in it.
    static func card(in s: CGSize) -> (unit: Double, rect: CGRect) {
        let u = min(s.width / size.width, s.height / size.height)
        return (u, CGRect(x: (s.width - size.width * u) / 2, y: (s.height - size.height * u) / 2, width: size.width * u, height: size.height * u))
    }

    var body: some View {
        GeometryReader { g in
            let (u, card) = Self.card(in: g.size), m = Self.spill * u
            Canvas { c, _ in
                c.translateBy(x: card.minX + m, y: card.minY + m)
                draw(c, unit: u, size: card.size)
            }
            .padding(-m)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.label)
        .accessibilityAddTraits(.isImage)
        .accessibilityIdentifier("card.tree")
    }

    static var label: String { L10n.t("xmas.endingLabel") + (hasGift ? (L10n.t("sep") == ", " ? " " : "") + L10n.t("xmas.gift") : "") }

    private func draw(_ c: GraphicsContext, unit u: Double, size: CGSize) {
        let w = size.width / 2, left = CGRect(x: 0, y: 0, width: w, height: size.height), right = CGRect(x: w, y: 0, width: w, height: size.height)
        if !hc {
            var s = c
            s.addFilter(.blur(radius: 0.32 * u))
            s.fill(Path(ellipseIn: CGRect(x: 0.7 * u, y: size.height - 0.5 * u, width: size.width - 1.4 * u, height: 0.95 * u)), with: .color(.black.opacity(0.75)))
        }
        CardDraw.page(left, left: true, hc: hc, in: c)
        CardDraw.page(right, left: false, hc: hc, in: c)

        // the snow has settled over every scrap of paper in the tree; what lay outside it has melted
        let rows = Self.widths.count
        let boughs = CardDraw.snow(rows: rows) { d, r in r >= 0 && r < rows && d >= 0 && d < Self.widths[r] }
        let bank = CardDraw.ground(Double(rows))
        for isLeft in [true, false] {
            var p = c
            p.clip(to: CardDraw.sheet((isLeft ? left : right).insetBy(dx: hc ? 1 : 0, dy: hc ? 1 : 0), left: isLeft))
            p.translateBy(x: w, y: Self.top * u); p.scaleBy(x: isLeft ? -u : u, y: u)
            p.fill(bank, with: .linearGradient(Gradient(colors: [.white, Night.bankLow]), startPoint: CGPoint(x: 0, y: bank.boundingRect.minY), endPoint: CGPoint(x: 0, y: bank.boundingRect.maxY)))
            CardDraw.fill(snow: boughs, in: p)
        }
        // the page on the right stands a hair higher: its shade lies on the snow beside the crease
        var shade = c
        shade.clip(to: CardDraw.sheet(left, left: true))
        shade.fill(Path(CGRect(x: w - 0.75 * u, y: 0, width: 0.75 * u, height: size.height)), with: .linearGradient(
            Gradient(stops: [.init(color: .black.opacity(0), location: 0), .init(color: Color(hex: 0x0A1C3C, alpha: 0.05), location: 0.5), .init(color: Color(hex: 0x0A1C3C, alpha: hc ? 0.08 : 0.13), location: 1)]),
            startPoint: CGPoint(x: w - 0.75 * u, y: 0), endPoint: CGPoint(x: w, y: 0)))
        c.fill(Path(CGRect(x: w - 0.5, y: 0, width: 1, height: size.height)), with: .color(hc ? Night.paper.opacity(0.7) : Color(hex: 0xB4D0F6, alpha: 0.16)))

        // the board's own squares from here on
        var f = c
        f.translateBy(x: Self.side * u, y: Self.top * u); f.scaleBy(x: u, y: u)
        for (r, row) in Self.level.map.enumerated() { for (x, t) in row.enumerated() where t == "x" { CardDraw.stone(at: CGPoint(x: Double(x), y: Double(r)), hc: hc, in: f) } }
        let way = CardDraw.thread(Self.snug(ribbon))
        if !way.isEmpty {
            CardDraw.stroke(thread: progress >= 1 ? way : way.trimmedPath(from: 0, to: max(0.001, progress)), in: f)
            if !Self.hasGift {
                var k = f
                k.opacity = max(0, min(1, (progress - 0.94) / 0.06))
                CardDraw.knot(at: Self.knot, in: k)
            }
        }
        if Self.hasGift {
            var k = f
            k.opacity = tied
            k.translateBy(x: Self.knot.x, y: Self.knot.y); k.scaleBy(x: 0.8 + 0.2 * tied, y: 0.8 + 0.2 * tied)
            CardDraw.gift(at: .zero, in: k)
        }
        var her = f
        her.translateBy(x: 4.38, y: 0.12)
        CardDraw.lamp(.end, in: her)
        CardDraw.her(.end, in: her)
        var him = f
        let at = Self.him(on: way, progress)
        him.translateBy(x: at.x, y: at.y)
        CardDraw.him(in: him)
    }

    /// He walks at the ribbon's end, and from the knot steps back to his side of the tip.
    private static func him(on way: Path, _ progress: Double) -> CGPoint {
        let rest = CGPoint(x: 2.62, y: 0.12)
        guard progress < 1, !way.isEmpty, let q = progress <= 0.001 ? way.trimmedPath(from: 0, to: 0.001).currentPoint : way.trimmedPath(from: 0, to: progress).currentPoint else { return rest }
        let k = max(0, (progress - 0.88) / 0.12), e = k * k * (3 - 2 * k)
        return CGPoint(x: (q.x - 0.5) * (1 - e) + rest.x * e, y: (q.y - 0.85) * (1 - e) + rest.y * e)
    }

    /// The same squares, drawn snug: on the ground the ribbon runs along the foot of the tree, at the tips it keeps inside the
    /// boughs, and it ends in the knot (the web card's main.js `snug`).
    static func snug(_ ribbon: [Cell]) -> [CGPoint] {
        guard ribbon.count > 1 else { return [] }
        var pts = ribbon.map { p -> CGPoint in
            let onTree = p.r < widths.count, x = Double(p.c) + 0.5 - 4, w = Double(onTree ? widths[max(0, p.r)] : widths.last!)
            return CGPoint(x: 4 + (x < 0 ? -1 : 1) * min(abs(x), w - (onTree ? 0.72 : 0.95)), y: Double(p.r) + (onTree ? 0.5 : 0.2))
        }
        pts[pts.count - 1] = knot
        return pts
    }
}

/// A little snow falling behind the card. Reduce Motion: it hangs still.
struct Flakes: View {
    /// No snow above this line (window coordinates): between the words of a title a flake reads as a mark.
    var clear = 0.0
    private struct Flake { let x, y, r, v, p: Double }
    private static let all: [Flake] = {
        var g = SystemRandomNumberGenerator()
        return (0..<70).map { _ in Flake(x: .random(in: 0...1, using: &g), y: .random(in: 0...1, using: &g), r: .random(in: 0.8...2.6, using: &g), v: .random(in: 9...27, using: &g), p: .random(in: 0...7, using: &g)) }
    }()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: AppSettings.shared.motionReduced)) { tl in
            Canvas { c, s in
                let t = AppSettings.shared.motionReduced ? 0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000)
                let n = min(Self.all.count, Int(s.width * s.height / 9000)), h = s.height + 8
                for f in Self.all.prefix(n) {
                    let y = (f.y * h + f.v * t).truncatingRemainder(dividingBy: h) - 4, x = f.x * s.width + sin(f.p + t * 0.6) * 8
                    c.fill(Path(ellipseIn: CGRect(x: x - f.r, y: y - f.r, width: 2 * f.r, height: 2 * f.r)), with: .color(Color(hex: 0xE2ECFC, alpha: 0.55)))
                }
            }
        }
        .mask {
            VStack(spacing: 0) {
                Color.clear.frame(height: clear)
                LinearGradient(colors: [clear > 0 ? .clear : .black, .black], startPoint: .top, endPoint: .bottom).frame(height: 28)
                Color.black
            }
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
