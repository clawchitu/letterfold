import SwiftUI
import FoldCore

// 十七 · 应 (docs/plan-1.2.md §4.1, fold-proto design-vol5.md §3): the chapter opener's small book, and what the 「应」 slip needs: her as
// the small book draws her, the slip's icon and its bookmark glyph.

// MARK: - the opener's book

/// 「你走一步，对岸的灯动了一下。」 The book lies open at dusk: her page above the crease, written on, her lamp the only light; yours below,
/// blank. You turn your back and take one step away; a beat later the lamp swings, and the light moves with her to the next lines.
/// Reduce motion: the last frame, still. High contrast: white pages, black lines, no writing and no glow.
struct ReplyBook: View {
    @Environment(\.highContrast) private var hc
    @State private var start: Date?
    static let duration = 2.4

    var body: some View {
        ZStack {
            if let start, !AppSettings.shared.motionReduced {
                TimelineView(.animation(paused: Date().timeIntervalSince(start) > Self.duration + 0.1)) { ctx in
                    ReplyBookFrame(t: min(Self.duration, ctx.date.timeIntervalSince(start)), hc: hc)
                }
            } else {
                ReplyBookFrame(t: Self.duration, hc: hc)
            }
        }
        .onAppear { if start == nil { start = Date() } }
        .accessibilityHidden(true)
    }
}

/// One moment of it.
struct ReplyBookFrame: View {
    let t: Double
    var hc = false

    private static func ease(_ u: Double) -> Double { let u = min(1, max(0, u)); return u * u * (3 - 2 * u) }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, s = w * 0.186, gap = s * 0.14
            let page = CGRect(x: w * 0.03, y: h * 0.03, width: w * 0.94, height: h * 0.47)
            // two rows of three on each page, the crease across the middle
            let x = { (i: Int) in w * 0.5 + (Double(i) - 1) * (s + gap) }
            let y = { (j: Double) in h * 0.5 + (j < 0 ? j + 0.5 : j - 0.5) * (s + gap) + (j < 0 ? -1 : 1) * h * 0.012 }
            let you = Self.ease((t - 0.55) / 0.42), her = Self.ease((t - 0.95) / 0.5)
            // the lamp swings as she sets out, and settles after she has stopped
            let since = t - 0.95, swing = since <= 0 ? 0 : 16 * exp(-2.6 * since) * sin(since * 9)
            let mine = CGPoint(x: x(1), y: y(1) + (y(2) - y(1)) * you), hers = CGPoint(x: x(1), y: y(-1) + (y(-2) - y(-1)) * her)
            let lamp = CGPoint(x: hers.x - s * 0.27 + swing * 0.12, y: hers.y - s * 0.12)
            ZStack(alignment: .topLeading) {
                Group {
                    Rectangle().fill(hc ? Tok.hcPaper : PaperState.reply.color.mix(with: .white, by: 0.2)).frame(width: page.width, height: page.height).offset(x: page.minX, y: page.minY)
                    Rectangle().fill(hc ? Tok.hcPaper : PaperState.reply.color.mix(with: Color(hex: 0x8A7A62), by: 0.06)).frame(width: page.width, height: page.height).offset(x: page.minX, y: page.maxY)
                }
                .shadow(color: .black.opacity(hc ? 0 : 0.12), radius: 4, y: 2)
                ForEach(0..<3, id: \.self) { i in
                    ForEach([-2.0, -1, 1, 2], id: \.self) { j in PathTile(size: s, paper: .reply).frame(width: s, height: s).position(x: x(i), y: y(j)) }
                }
                if !hc {
                    // her writing, faint everywhere and dark where the lamp stands
                    ReplyWriting(ink: 0.13, scale: 0.5).frame(width: page.width, height: page.height).offset(x: page.minX, y: page.minY)
                    ReplyWriting(ink: 0.3, scale: 0.5).frame(width: page.width, height: page.height)
                        .mask { RadialGradient(colors: [.black, .clear], center: UnitPoint(x: (lamp.x - page.minX) / page.width, y: (lamp.y - page.minY) / page.height), startRadius: 0, endRadius: s * 1.25) }
                        .offset(x: page.minX, y: page.minY)
                    RadialGradient(colors: [Tok.lamp.opacity(0.62), Tok.lamp.opacity(0.24), .clear], center: UnitPoint(x: (lamp.x - page.minX) / page.width, y: (lamp.y - page.minY) / page.height),
                                   startRadius: 0, endRadius: s * 1.7)
                        .frame(width: page.width, height: page.height).offset(x: page.minX, y: page.minY)
                }
                // the crease
                if hc {
                    Rectangle().strokeBorder(Tok.hcInk, lineWidth: 1.5).frame(width: page.width, height: page.height * 2).offset(x: page.minX, y: page.minY)
                    Rectangle().fill(Tok.hcInk).frame(width: page.width, height: 1.5).offset(x: page.minX, y: page.maxY - 0.75)
                } else {
                    LinearGradient(colors: [.clear, .black.opacity(0.09), .clear], startPoint: .top, endPoint: .bottom).frame(width: page.width, height: h * 0.05).offset(x: page.minX, y: page.maxY - h * 0.025)
                    Rectangle().fill(Tok.ink900.opacity(0.2)).frame(width: page.width, height: 0.8).offset(x: page.minX, y: page.maxY - 0.4)
                }
                // your thread: one stitch
                if you > 0 {
                    let a = CGPoint(x: x(1), y: y(1) + s * 0.16)
                    Circle().stroke(hc ? Tok.hcLine : Tok.threadAged, lineWidth: 1.3).frame(width: 5.5, height: 5.5).position(a)
                    Path { p in p.move(to: CGPoint(x: a.x, y: a.y + 3)); p.addLine(to: CGPoint(x: a.x, y: max(a.y + 3, mine.y + s * 0.1))) }
                        .stroke(hc ? Tok.hcLine : Tok.threadAged, style: StrokeStyle(lineWidth: hc ? 2.2 : 1.7, lineCap: .round, dash: [4.5, 3.2]))
                }
                Group {
                    if hc { SmallFigure(her: true, frame: her > 0 && her < 1 ? 1 : 0, droop: swing) }
                    else { Recipient(frame: her > 0 && her < 1 ? 1 : 0, droop: swing) }
                }
                .frame(width: s * 0.74, height: s).position(x: hers.x, y: hers.y - s * 0.12)
                // you face her, then turn your back on her
                Group {
                    if hc { SmallFigure(her: false, frame: you > 0 && you < 1 ? 1 : 0, left: t < 0.35) }
                    else { Puppet(frame: you > 0 && you < 1 ? 1 : 0, facingLeft: t < 0.35) }
                }
                .frame(width: s * 0.74, height: s).position(x: mine.x, y: mine.y - s * 0.12)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Either of you in one ink, for sizes where the figures' own white edges would eat them: high contrast here, and the slip's icon.
struct SmallFigure: View {
    let her: Bool
    var frame = 0
    var left = false
    var droop = 0.0
    @Environment(\.highContrast) private var hc

    var body: some View {
        let ink = hc ? Color.black : Tok.figure
        if her {
            ZStack {
                RecipientShape(frame: frame).fill(ink)
                GeometryReader { g in
                    let w = g.size.width, h = g.size.height
                    RecipientPole().stroke(ink, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                    RoundedRectangle(cornerRadius: w * 0.05).fill(hc ? Color.white : Tok.lamp)
                        .overlay(RoundedRectangle(cornerRadius: w * 0.05).stroke(ink, lineWidth: 1))
                        .frame(width: w * 0.28, height: w * 0.32).position(x: w * 0.12, y: h * 0.49)
                }
                .rotationEffect(.degrees(-droop), anchor: UnitPoint(x: 0.28, y: 0.42))
            }
        } else {
            ZStack {
                PuppetShape(frame: frame).fill(ink)
                PuppetCane(frame: frame).stroke(ink, style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
            }
            .scaleEffect(x: left ? -1 : 1)
        }
    }
}

// MARK: - the slip

/// Her in the small book: a dot like yours, a lamp on a short pole. The lamp hangs lower while she waits, and flares where you meet.
struct HerDot: View {
    var droop = 0.0
    var met = false
    @Environment(\.highContrast) private var hc

    var body: some View {
        ZStack {
            if !hc { Circle().fill(Tok.lamp.opacity(met ? 0.75 : 0.45)).frame(width: 13, height: 13).blur(radius: met ? 3 : 2).offset(x: -8, y: -2) }
            ZStack {
                Path { p in p.move(to: CGPoint(x: 9, y: 9)); p.addLine(to: CGPoint(x: 1, y: 4.6)); p.addLine(to: CGPoint(x: 1, y: 6.5)) }
                    .stroke(hc ? Color.black : Tok.figure, style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
                RoundedRectangle(cornerRadius: 0.8).fill(hc ? Color.white : Tok.lamp)
                    .overlay(RoundedRectangle(cornerRadius: 0.8).stroke(hc ? Color.black : Tok.figure, lineWidth: 0.9))
                    .frame(width: 4, height: 4.8).position(x: 1, y: 8.8)
            }
            .frame(width: 18, height: 18)
            .rotationEffect(.degrees(-34 * droop))
            Circle().fill(hc ? Color.white : Tok.figure)
                .overlay(Circle().stroke(hc ? Color.black : Tok.paperNew.opacity(0.8), lineWidth: hc ? 1.6 : 0.6))
                .frame(width: 8, height: 8)
        }
        .frame(width: 18, height: 18)
    }
}

/// The slip's icon: you and her in miniature, the crease between you.
struct ReplyGlyph: View {
    let size: Double
    var hc = false

    var body: some View {
        ZStack {
            Path { p in p.move(to: CGPoint(x: size * 0.48, y: 0)); p.addLine(to: CGPoint(x: size * 0.48, y: size)) }
                .stroke(hc ? Color.black : Tok.threadAged, style: StrokeStyle(lineWidth: hc ? 1.4 : 1.1, lineCap: .round, dash: [2.2, 2.6]))
            SmallFigure(her: false).frame(width: size * 0.72, height: size * 0.94).position(x: size * 0.15, y: size * 0.5)
            SmallFigure(her: true).frame(width: size * 0.72, height: size * 0.94).position(x: size * 0.93, y: size * 0.5)
        }
        .frame(width: size, height: size)
    }
}

/// The bookmark's outline of the same: him with his stick, her with her lamp, the crease between.
nonisolated struct ReplyOutline: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        func robe(_ x: Double) {
            p.addEllipse(in: CGRect(x: r.minX + (x - 0.085) * r.width, y: r.minY + 0.05 * r.height, width: 0.17 * r.width, height: 0.17 * r.height))
            p.move(to: pt(x - 0.06, 0.32)); p.addLine(to: pt(x - 0.13, 0.95)); p.addLine(to: pt(x + 0.13, 0.95)); p.addLine(to: pt(x + 0.06, 0.32)); p.closeSubpath()
        }
        robe(0.06); robe(0.96)
        // his hat's brim and his stick; her lamp on its pole
        p.move(to: pt(-0.08, 0.04)); p.addLine(to: pt(0.2, 0.04))
        p.move(to: pt(0.27, 0.42)); p.addLine(to: pt(0.29, 0.95))
        p.move(to: pt(0.86, 0.46)); p.addLine(to: pt(0.72, 0.38)); p.addLine(to: pt(0.72, 0.46))
        p.addRect(CGRect(x: r.minX + 0.65 * r.width, y: r.minY + 0.46 * r.height, width: 0.14 * r.width, height: 0.2 * r.height))
        for y in [0.0, 0.3, 0.6, 0.9] { p.move(to: pt(0.47, y)); p.addLine(to: pt(0.47, y + 0.12)) }
        return p
    }
}
