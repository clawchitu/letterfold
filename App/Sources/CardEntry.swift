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
    /// Whoever has solved a card level keeps it, at the end of every volume's page, all year.
    static var showsOnMap: Bool { CardProgress.shared.played }
}

/// The card's face: night-blue paper, snow, and half a tree, cut off at the card's right edge with its lamp on top.
struct CardFace: View {
    @Environment(\.highContrast) private var hc
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            // snow in the air, on the empty side
            for (x, y, r) in [(0.17, 0.15, 0.022), (0.46, 0.10, 0.016), (0.30, 0.34, 0.018), (0.13, 0.52, 0.016), (0.62, 0.22, 0.014), (0.24, 0.72, 0.018)] {
                c.fill(Path(ellipseIn: CGRect(x: x * w - r * w, y: y * h - r * w, width: 2 * r * w, height: 2 * r * w)), with: .color(Night.snow.opacity(0.85)))
            }
            c.fill(HalfTreeShape().path(in: CGRect(origin: .zero, size: size)), with: .color(Night.snow))
            // her lamp, for a star
            let lamp = CGPoint(x: w, y: h * 0.15), glow = w * 0.30
            c.fill(Path(ellipseIn: CGRect(x: lamp.x - glow, y: lamp.y - glow, width: 2 * glow, height: 2 * glow)),
                   with: .radialGradient(Gradient(colors: [Night.lamp.opacity(0.75), Night.lamp.opacity(0)]), center: lamp, startRadius: 0, endRadius: glow))
            let r = w * 0.075
            c.fill(Path(ellipseIn: CGRect(x: lamp.x - r, y: lamp.y - r, width: 2 * r, height: 2 * r)), with: .color(Night.lamp))
        }
        .background(hc ? Night.hcPaper : Night.paper)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay { RoundedRectangle(cornerRadius: 3).strokeBorder(hc ? .white : Night.snow.opacity(0.35), lineWidth: hc ? 1.5 : 0.8) }
        .accessibilityHidden(true)
    }
}

/// The left half of a three-tiered tree standing on the right edge.
nonisolated struct HalfTreeShape: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            let at = { (x: Double, y: Double) in CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
            p.move(to: at(1, 0.17))
            for (x, y) in [(0.70, 0.40), (0.84, 0.40), (0.52, 0.60), (0.72, 0.60), (0.34, 0.82), (0.88, 0.82), (0.88, 0.91), (1, 0.91)] { p.addLine(to: at(x, y)) }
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
            .accessibilityShowsLargeContentViewer { CardFace().frame(width: 64, height: 94); Text(L10n.t("xmas.app.title")) }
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
    let action: () -> Void
    let fonts = FontBook.shared
    @Environment(\.highContrast) private var hc
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("xmas.app.title")).font(fonts.songti(.semibold, 17, relativeTo: .headline)).foregroundStyle(Night.ink)
                Text(L10n.t("xmas.app.kind")).font(.caption).foregroundStyle(Night.ink700)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 14).padding(.trailing, 46).padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(alignment: .trailing) { CardFaceEdge().frame(width: 44) }
            .background(hc ? Night.hcPaper : Night.paper)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay { if hc { RoundedRectangle(cornerRadius: 6).strokeBorder(.black, lineWidth: 2) } }
            .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.t("xmas.app.label"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("map.card")
    }

    /// The half tree and its lamp alone, on the card's right edge.
    private struct CardFaceEdge: View {
        var body: some View {
            HalfTreeShape().fill(Night.snow)
                .overlay { GeometryReader { g in Circle().fill(Night.lamp).frame(width: 8, height: 8).position(x: g.size.width, y: g.size.height * 0.15) } }
                .accessibilityHidden(true)
        }
    }
}
