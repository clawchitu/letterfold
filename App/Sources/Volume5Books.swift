import SwiftUI
import FoldCore

// 十八 · 渡, 十九 · 封, 二十 · 寄 (docs/plan-1.2.md §4.2 – 4.4): the small books of their chapter openers, beside `ReplyBook`
// (Chapter17Book.swift). Reduce motion: the last frame, still. High contrast: white pages, black lines, no glow and no shadow.

/// Plays a small book once and rests on its last frame.
struct OpenerFilm<Frame: View>: View {
    let duration: Double
    @ViewBuilder let frame: (_ t: Double, _ hc: Bool) -> Frame
    @Environment(\.highContrast) private var hc
    @State private var start: Date?

    var body: some View {
        ZStack {
            if let start, !AppSettings.shared.motionReduced {
                TimelineView(.animation(paused: Date().timeIntervalSince(start) > duration + 0.1)) { ctx in
                    frame(min(duration, max(0, ctx.date.timeIntervalSince(start))), hc)
                }
            } else {
                frame(duration, hc)
            }
        }
        .onAppear { if start == nil { start = Date() } }
        .accessibilityHidden(true)
    }
}

private func ease(_ u: Double) -> Double { let u = min(1, max(0, u)); return u * u * (3 - 2 * u) }

/// The pages of a small book lying open: hers above the crease, yours below; the squares' places on them.
private struct SmallBook {
    let w: Double, h: Double
    var s: Double { w * 0.186 }
    var step: Double { s * 1.14 }
    /// Hers; yours is the same size under it.
    var page: CGRect { CGRect(x: w * 0.03, y: h * 0.03, width: w * 0.94, height: h * 0.47) }
    /// Column 0 – 2 from the left; row −2, −1 up her page from the crease, 1, 2 down yours.
    func at(_ i: Double, _ j: Double) -> CGPoint {
        CGPoint(x: w * 0.5 + (i - 1) * step, y: h * 0.5 + (j < 0 ? j + 0.5 : j - 0.5) * step + (j < 0 ? -1 : 1) * h * 0.012)
    }

    @ViewBuilder func sheet(hers: Bool, hc: Bool) -> some View {
        Rectangle().fill(hc ? Tok.hcPaper : PaperState.reply.color.mix(with: hers ? .white : Color(hex: 0x8A7A62), by: hers ? 0.2 : 0.06))
            .overlay { if hc { Rectangle().strokeBorder(Tok.hcInk, lineWidth: 1.5) } }
            .frame(width: page.width, height: page.height)
            .shadow(color: .black.opacity(hc ? 0 : 0.12), radius: 4, y: 2)
            .position(x: page.midX, y: hers ? page.midY : page.maxY + page.height / 2)
    }
    @ViewBuilder func crease(hc: Bool) -> some View {
        if hc { Rectangle().fill(Tok.hcInk).frame(width: page.width, height: 1.5).position(x: page.midX, y: page.maxY) }
        else {
            LinearGradient(colors: [.clear, .black.opacity(0.09), .clear], startPoint: .top, endPoint: .bottom).frame(width: page.width, height: h * 0.05).position(x: page.midX, y: page.maxY)
            Rectangle().fill(Tok.ink900.opacity(0.2)).frame(width: page.width, height: 0.8).position(x: page.midX, y: page.maxY)
        }
    }
}

// MARK: - 十八 · 渡

/// 「你一斜，我就滑。」 The lamp is on your bank: your page leans with a stone on it, and the stone's shadow lies over the gap in hers. She steps
/// onto it; the page leans a little further, and the shadow carries her one square. Where it
/// took her up a faint empty place is left.
struct FerryBook: View {
    var body: some View { OpenerFilm(duration: 2.3) { FerryBookFrame(t: $0, hc: $1) } }
}

struct FerryBookFrame: View {
    let t: Double
    var hc = false

    var body: some View {
        GeometryReader { g in
            let b = SmallBook(w: g.size.width, h: g.size.height), w = b.w, h = b.h, s = b.s
            let aboard = ease((t - 0.35) / 0.4), ride = ease((t - 1.0) / 0.8)
            let shade = CGPoint(x: b.at(1, -1).x, y: b.at(1, -1).y + (b.at(1, -2).y - b.at(1, -1).y) * ride)
            let from = b.at(0, -1), her = CGPoint(x: from.x + (b.at(1, -1).x - from.x) * aboard, y: aboard < 1 ? from.y : shade.y)
            // the page that leans: the further it leans, the shorter and the wider at its free edge
            let deep = h * (0.40 - 0.07 * ride), flare = w * (0.05 + 0.03 * ride), top = b.page.maxY
            let swing = ride <= 0 || t > 2.2 ? 0 : 9 * sin((t - 1.0) * 8) * exp(-1.2 * (t - 1.0))
            ZStack(alignment: .topLeading) {
                b.sheet(hers: true, hc: hc)
                // her page: a column of squares either side, nothing down the middle
                ForEach([0.0, 2], id: \.self) { i in ForEach([-2.0, -1], id: \.self) { j in PathTile(size: s, paper: .reply).frame(width: s, height: s).position(b.at(i, j)) } }
                // where the shadow took her up: an empty place and a little of her light, so that the last frame alone tells she was carried
                ZStack {
                    if !hc { Circle().fill(RadialGradient(colors: [Tok.lamp.opacity(0.6), Tok.lamp.opacity(0)], center: .center, startRadius: 0, endRadius: s * 0.62)).frame(width: s * 1.24, height: s * 1.24) }
                    RoundedRectangle(cornerRadius: 3).stroke(hc ? Tok.hcInk : Tok.shade.opacity(0.55), style: StrokeStyle(lineWidth: hc ? 1.6 : 1, dash: [3, 2.6])).frame(width: s * 0.92, height: s * 0.92)
                }
                .opacity(ride).position(b.at(1, -1))
                ShadeMark(size: s).position(shade)
                Group {
                    let step = aboard > 0 && aboard < 1 ? 1 : 0
                    if hc {
                        // one ink with a wide white edge: over the hatch her own outline would be lost
                        ZStack {
                            RecipientShape(frame: step).stroke(Tok.hcPaper, style: StrokeStyle(lineWidth: 6, lineJoin: .round))
                            RecipientPole().stroke(Tok.hcPaper, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                            SmallFigure(her: true, frame: step, droop: swing)
                        }
                    } else { Recipient(frame: step, droop: swing, rim: aboard > 0.5) }
                }
                    .frame(width: s * 0.74, height: s).position(x: her.x, y: her.y - s * 0.12)
                // yours, leaning towards us with the lamp behind it
                let quad = Path { p in
                    p.addLines([CGPoint(x: b.page.minX, y: top), CGPoint(x: b.page.maxX, y: top), CGPoint(x: b.page.maxX + flare - w * 0.03, y: top + deep), CGPoint(x: b.page.minX - flare + w * 0.03, y: top + deep)]); p.closeSubpath()
                }
                quad.fill(hc ? Tok.hcPaper : PaperState.reply.color)
                    .overlay(hc ? nil : RadialGradient(colors: [Tok.lamp.opacity(0.75), Tok.lamp.opacity(0.25), .clear], center: UnitPoint(x: 0.5, y: 0.74), startRadius: 0, endRadius: w * 0.5).mask(quad))
                    .overlay(quad.stroke(hc ? Tok.hcInk : Tok.edgeLower.opacity(0.5), lineWidth: hc ? 1.5 : 0.75))
                    .shadow(color: .black.opacity(hc ? 0 : 0.12), radius: 4, y: 2)
                // the stone on its other side, a cut-out in the light
                RoundedRectangle(cornerRadius: 3).fill(hc ? Tok.hcInk : Tok.stoneBottom.opacity(0.85))
                    .frame(width: s * 0.8, height: s * 0.62 * (deep / (h * 0.4))).position(x: w * 0.5, y: top + deep * 0.5)
            }
        }
    }
}

// MARK: - 十九 · 封

/// A drop of sealing wax with a small square print pressed in it: round and red, where glue is a drop and amber.
/// High contrast: a black ring with a square inside.
struct WaxDrop: View {
    let size: Double
    /// Before the book has shut on it there is nothing pressed in it.
    var printed = true
    @Environment(\.highContrast) private var hc

    var body: some View {
        let side = size * 0.42
        ZStack {
            if hc {
                Circle().fill(Tok.hcPaper); Circle().strokeBorder(Tok.hcInk, lineWidth: max(1.5, size * 0.12))
            } else {
                Circle().fill(Tok.sealMuted)
                Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .clear, .black.opacity(0.22)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.8, size * 0.09))
            }
            if printed { Rectangle().stroke(hc ? Tok.hcInk : Tok.paperNew.opacity(0.92), lineWidth: max(1, size * 0.09)).frame(width: side, height: side) }
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(hc ? 0 : 0.22), radius: 0.8, y: 0.8)
        .accessibilityHidden(true)
    }
}

/// 「一滴蜡。」 A drop of wax on your page; hers comes down on it, a flash of vermilion; it opens again, and from the wax a short bridge runs to the
/// crease on either side.
struct SealBook: View {
    var body: some View { OpenerFilm(duration: 2.4) { SealBookFrame(t: $0, hc: $1) } }
}

struct SealBookFrame: View {
    let t: Double
    var hc = false

    var body: some View {
        GeometryReader { g in
            let b = SmallBook(w: g.size.width, h: g.size.height), w = b.w, s = b.s
            // how far her page has come over: 0 open, 1 shut
            let shut = ease((t - 0.3) / 0.65) * (1 - ease((t - 1.35) / 0.65))
            let sealed = t >= 0.95, flash = t < 0.95 ? 0 : max(0, 1 - (t - 0.95) / 0.45), bridge = ease((t - 1.95) / 0.35)
            let k = cos(shut * .pi), top = b.page.maxY, wax = b.at(1, 1), hers = b.at(1, -1)
            ZStack(alignment: .topLeading) {
                b.sheet(hers: false, hc: hc)
                ForEach(0..<3, id: \.self) { i in ForEach([1.0, 2], id: \.self) { j in PathTile(size: s, paper: .reply).frame(width: s, height: s).position(b.at(Double(i), j)) } }
                bar(from: wax, to: top, grow: bridge)
                WaxDrop(size: s * 0.5, printed: sealed).position(wax)
                if k > 0.02 {
                    // her page's face, foreshortened as it rises, its free edge nearer us
                    ZStack(alignment: .topLeading) {
                        b.sheet(hers: true, hc: hc)
                        ForEach(0..<3, id: \.self) { i in ForEach([-2.0, -1], id: \.self) { j in PathTile(size: s, paper: .reply).frame(width: s, height: s).position(b.at(Double(i), j)) } }
                        bar(from: hers, to: top, grow: bridge)
                    }
                    .frame(width: w, height: b.h, alignment: .topLeading)
                    .scaleEffect(x: 1, y: k, anchor: UnitPoint(x: 0.5, y: top / b.h))
                } else if k < -0.02 {
                    // its back, coming down over yours; shut, the wax shows through where it holds the two together
                    let deep = b.page.height * -k, out = w * 0.03 * sin(shut * .pi)
                    let back = Path { p in
                        p.addLines([CGPoint(x: b.page.minX, y: top), CGPoint(x: b.page.maxX, y: top), CGPoint(x: b.page.maxX + out, y: top + deep), CGPoint(x: b.page.minX - out, y: top + deep)]); p.closeSubpath()
                    }
                    back.fill(hc ? Tok.hcPaper : Tok.paperBack).overlay(back.stroke(hc ? Tok.hcInk : Tok.edgeLower.opacity(0.5), lineWidth: hc ? 1.5 : 0.75))
                        .shadow(color: .black.opacity(hc ? 0 : 0.16), radius: 4, y: 2)
                    if sealed {
                        let at = CGPoint(x: wax.x, y: top + (wax.y - top) * -k)
                        Circle().fill(RadialGradient(colors: [Tok.sealMuted.opacity(hc ? 0 : 0.75), Tok.sealMuted.opacity(0)], center: .center, startRadius: 0, endRadius: s * 1.05))
                            .frame(width: s * 2.1, height: s * 2.1).opacity(flash).position(at)
                        WaxDrop(size: s * 0.5 * (1 + 0.35 * flash)).scaleEffect(x: 1, y: -k).position(at)
                    }
                }
                b.crease(hc: hc)
                // where the bridge meets the crease, a dot on either page
                ForEach([-1.0, 1], id: \.self) { side in
                    Circle().fill(hc ? Tok.hcInk : Tok.sealMuted).frame(width: 5.6, height: 5.6).position(x: wax.x, y: top + side * w * 0.022).opacity(bridge)
                }
            }
        }
    }

    /// Half a bridge: from the middle of a square to the crease. High contrast: black on a white edge.
    private func bar(from a: CGPoint, to y: Double, grow: Double) -> some View {
        let p = Path { p in p.move(to: a); p.addLine(to: CGPoint(x: a.x, y: a.y + (y - a.y) * grow)) }
        return ZStack {
            if hc { p.stroke(Tok.hcPaper, style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
            p.stroke(hc ? Tok.hcInk : Tok.sealMuted, style: StrokeStyle(lineWidth: hc ? 3 : 3.4, lineCap: .round))
        }
        .opacity(grow > 0 ? 1 : 0)
    }
}

// MARK: - 二十 · 寄

/// 「两个人、一滴蜡，书合上，再打开那一叠还封着。」 The three leaves of 三折's opener, edge on, with a drop of wax: the third leaf folds in, the book
/// shuts and lies level, a flash of vermilion; it opens, and a bridge of wax still joins its two sides.
struct SendBook: View {
    var body: some View { OpenerFilm(duration: 2.4) { SendBookFrame(t: $0, hc: $1) } }
}

struct SendBookFrame: View {
    let t: Double
    var hc = false

    var body: some View {
        // the third leaf stands already: so the two flat ones fill the width, and every moment is drawn at one size
        let flap = 95 + 85 * ease((t - 0.1) / 0.55), shut = ease((t - 0.75) / 0.6)
        let phi = 180 * shut - 130 * ease((t - 1.75) / 0.6), k = 1.55
        GeometryReader { g in
            TrifoldBookFrame(phi: phi, flap: flap, hc: hc, wax: TrifoldWax(sealed: t >= 1.35, flash: t < 1.35 ? 0 : max(0, 1 - (t - 1.35) / 0.4), scale: k))
                .scaleEffect(k, anchor: .topLeading)
                .offset(x: (0.5 - 0.40 * k) * g.size.width, y: (0.76 - 0.70 * k) * g.size.height)
        }
    }
}
