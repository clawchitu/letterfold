import SwiftUI
import FoldCore

// 圣诞小篇 《半棵树》 (docs/xmas-1.1.1.md): the ways in — the blue card tucked into the cover's fold in December, and the
// one kept on the map by whoever has played it.

extension SeasonalCard {
    /// Today; DEBUG: `-today yyyy-mm-dd`.
    static var today: Date {
        #if DEBUG
        if let s = UserDefaults.standard.string(forKey: "today"), let d = day(s, timeZone: .current) { return d }
        #endif
        return Date()
    }
    /// The cover holds the card: anyone may open it.
    static var showsOnCover: Bool { isInSeason(today, calendar: .current) }
    /// In season everybody has it, at the end of every volume's page; whoever has solved a card level keeps it there all year.
    static var showsOnMap: Bool { CardProgress.shared.played || showsOnCover }
}

/// The card's colours outside the card itself (the final table, fold-proto xmas-half-tree): the same whatever palette `Tok`
/// is answering with.
enum CardInk {
    static let desk = Color(hex: 0x0B1B38)
    static let paper = Color(hex: 0x1B4079)
    static let snow = Color(hex: 0xF6F9FF)
    static let snowLow = Color(hex: 0xCFDFF4)
    static let snowShade = Color(hex: 0x14315F, alpha: 0.30)
    static let lamp = Color(hex: 0xFFC766)
    static let text = Color(hex: 0xEEF4FF)
    static let text2 = Color(hex: 0xB3C6E4)
    static let edge = Color(hex: 0x7DA3D6)
    static let button = Color(hex: 0xF6F9FF)
    static let buttonText = Color(hex: 0x16305A)
}

/// The card's face: night-blue paper, snow, and half of the ending's tree, cut off at the card's right edge under her lamp.
struct CardFace: View {
    /// The size it is drawn at over its size in the fold: corners and edge grow with it.
    var scale = 1.0
    @Environment(\.highContrast) private var hc
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            for (x, y, r) in [(0.17, 0.13, 0.022), (0.46, 0.09, 0.016), (0.28, 0.32, 0.018), (0.12, 0.50, 0.016), (0.60, 0.20, 0.014)] {
                c.fill(Path(ellipseIn: CGRect(x: (x - r) * w, y: y * h - r * w, width: 2 * r * w, height: 2 * r * w)), with: .color(CardInk.snow.opacity(0.85)))
            }
            HalfTree.draw(&c, x: w, top: h * 0.19, unit: h * 0.13)
        }
        .background(hc ? Night.hcPaper : CardInk.paper)
        .clipShape(RoundedRectangle(cornerRadius: 3 * scale))
        .overlay { RoundedRectangle(cornerRadius: 3 * scale).strokeBorder(hc ? .white : CardInk.edge.opacity(0.6), lineWidth: (hc ? 1.5 : 0.8) * scale) }
        .accessibilityHidden(true)
    }
}

/// The left half of the ending's tree (fold-proto draw.js `bough()`): six rows of snow, 1 2 3 3 4 4 squares out from the
/// crease, each a bough over the one below. `unit` is a square.
enum HalfTree {
    static let rows = [1.0, 2, 3, 3, 4, 4]

    static func draw(_ c: inout GraphicsContext, x: Double, top: Double, unit u: Double) {
        for r in rows.indices.reversed() {
            let p = bough(r, x: x, top: top, u)
            c.fill(p.offsetBy(dx: 0, dy: 0.09 * u), with: .color(CardInk.snowShade))
            c.fill(p, with: .linearGradient(Gradient(stops: [.init(color: .white, location: 0), .init(color: Color(hex: 0xF3F7FF), location: 0.55), .init(color: CardInk.snowLow, location: 1)]),
                                            startPoint: CGPoint(x: x, y: top + Double(r) * u), endPoint: CGPoint(x: x, y: top + (Double(r) + 1.1) * u)))
        }
        // her lamp, over the crease and the tip
        let at = CGPoint(x: x, y: top - 0.55 * u), glow = 1.35 * u
        c.fill(Path(ellipseIn: CGRect(x: at.x - glow, y: at.y - glow, width: 2 * glow, height: 2 * glow)),
               with: .radialGradient(Gradient(stops: [.init(color: CardInk.lamp.opacity(0.5), location: 0), .init(color: CardInk.lamp.opacity(0.16), location: 0.5), .init(color: CardInk.lamp.opacity(0), location: 1)]),
                                     center: at, startRadius: 0, endRadius: glow))
        c.fill(Path(roundedRect: CGRect(x: at.x - 0.22 * u, y: at.y - 0.27 * u, width: 0.44 * u, height: 0.54 * u), cornerRadius: 0.13 * u), with: .color(CardInk.lamp))
    }

    private static func bough(_ row: Int, x: Double, top: Double, _ u: Double) -> Path {
        let r = Double(row), b = rows[row], above = row > 0 ? rows[row - 1] : 0
        let at = { (d: Double, y: Double) in CGPoint(x: x - d * u, y: top + y * u) }
        let o = row == 0 ? 0.05 : above >= b ? b - 0.36 : above - 0.02
        let y0 = r + (row == 0 ? 0.04 : -0.04), y1 = r + 0.97, tip = b + 0.07
        return Path { p in
            p.move(to: at(0, y0)); p.addLine(to: at(o, y0))
            p.addCurve(to: at(tip, r + 0.86), control1: at(o + (b - o) * 0.28, r + 0.42), control2: at(b - 0.16, r + 0.72))
            p.addQuadCurve(to: at(b - 0.12, y1), control: at(tip + 0.03, r + 0.99))
            // the lower edge hangs in soft scallops, one per square
            var from = b - 0.12
            for d in stride(from: b - 1, through: 0, by: -1) {
                p.addQuadCurve(to: at(d, y1), control: at((from + d) / 2, y1 + (row < rows.count - 1 ? 0.2 : 0.1)))
                from = d
            }
            p.closeSubpath()
        }
    }
}

/// Where the card sits on the cover: in the pocket of the mountain fold, in the margin right of 「折」 (which never grows
/// with the text size, so the margin is there at every size). All in the sheet's own space: y from the screen's top edge.
struct CardPocket {
    static let size = CGSize(width: 64, height: 94)
    /// How much of it shows above the fold.
    static let peek = 62.0
    static let tilt = 4.0
    let w: Double, foldL: Double, foldR: Double

    /// 「折」 is 212 pt wide on the centre line; the card clears it, and never runs off a narrow screen.
    var x: Double { min(w / 2 + 106 + 10 + Self.size.width / 2, w - 6 - Self.size.width / 2) }
    var foldY: Double { foldL + (foldR - foldL) * x / max(1, w) }
    /// What a finger or a focus ring gets: the part that shows, with a little air.
    var target: CGRect { CGRect(x: x - Self.size.width / 2 - 4, y: foldY - Self.peek - 8, width: Self.size.width + 8, height: Self.peek + 14) }
}

/// The card in the cover's fold, printed with the sheet so it lifts, turns and shows through with the page.
/// `out`: 0 tucked in … 1 clear of the pocket.
struct TuckedCard: View {
    let pocket: CardPocket
    let out: Double
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            CardFace()
                .frame(width: CardPocket.size.width, height: CardPocket.size.height)
                .compositingGroup()
                .shadow(color: .black.opacity(0.22), radius: 2 + 3 * out, x: 0, y: 1 + 2 * out)
                .rotationEffect(.degrees(CardPocket.tilt * (1 - out)))
                .offset(x: pocket.x - CardPocket.size.width / 2, y: pocket.foldY - CardPocket.peek - 46 * out)
            // the pocket's lip shades what goes into it
            FoldLine(left: pocket.foldL, right: pocket.foldR).stroke(.black.opacity(0.28), lineWidth: 5).blur(radius: 2)
                .mask(alignment: .topLeading) { Rectangle().frame(width: CardPocket.size.width).offset(x: pocket.x - CardPocket.size.width / 2) }
                .opacity(1 - out)
        }
        .clipShape(AboveFold(left: pocket.foldL, right: pocket.foldR))
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The sheet above the mountain fold.
nonisolated struct AboveFold: Shape {
    let left: Double, right: Double
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: right)); p.addLine(to: CGPoint(x: r.minX, y: left)); p.closeSubpath()
        }
    }
}

/// The tucked card's button: nothing of its own to see (the card is printed with the page); a press lifts the card a little.
struct CardPocketButton: View {
    @Binding var out: Double
    let action: () -> Void
    var body: some View {
        Button(action: action) { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(Lift(out: $out))
            .accessibilityLabel(L10n.t("xmas.app.label"))
            .accessibilityValue(CardProgress.shared.played ? "" : L10n.t("xmas.app.free"))
            .accessibilityShowsLargeContentViewer { CardFace().frame(width: 64, height: 94); Text(L10n.t("xmas.title")) }
            .accessibilityIdentifier("cover.card")
    }

    private struct Lift: ButtonStyle {
        @Binding var out: Double
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.onChange(of: configuration.isPressed) { _, down in
                guard !AppSettings.shared.motionReduced, out < 0.5 else { return }
                withAnimation(.easeOut(duration: 0.12)) { out = down ? 0.12 : 0 }
            }
        }
    }
}

/// The map's blue card, at the end of a volume's page.
struct MapCard: View {
    /// Not played yet: it says that nothing has to be unlocked.
    var free = false
    let action: () -> Void
    let fonts = FontBook.shared
    @Environment(\.highContrast) private var hc
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("xmas.title")).font(fonts.songti(.semibold, 17, relativeTo: .headline)).foregroundStyle(CardInk.text)
                Text(L10n.t("xmas.app.kind") + (free ? " · " + L10n.t("xmas.app.free") : "")).font(.caption).foregroundStyle(CardInk.text2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 14).padding(.trailing, 46).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background { Canvas { c, size in HalfTree.draw(&c, x: size.width, top: size.height * 0.26, unit: min(size.height * 0.12, 11)) } }
            .background(hc ? Night.hcPaper : CardInk.paper)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay { if hc { RoundedRectangle(cornerRadius: 6).strokeBorder(.black, lineWidth: 2) } }
            .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("xmas.app.label") + (free ? L10n.t("sep") + L10n.t("xmas.app.free") : ""))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("map.card")
    }
}
